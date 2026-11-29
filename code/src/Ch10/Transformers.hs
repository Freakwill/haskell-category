-- | Chapter 10: monad transformers and the mtl style.
module Ch10.Transformers
    ( MyStateT (..)
    , liftT
    , tick
    , tickTwice
    , failAfter
    , liftLeftLawOn
    , liftRightLawOn
    , stackStateInside
    , stackErrorInside
    , AppStack
    , appStack
    , mtlApp
    , mtlRun
    , mtlRunFails
    , mtlRunFailsStateKept
    , manualCheck
    , countedCheck
    ) where

import           Control.Monad.Except          (MonadError, throwError)
import           Control.Monad.Reader          (MonadReader, ask)
import           Control.Monad.State           (MonadState, get, modify)
import           Control.Monad.Trans.Class     (MonadTrans (lift))
import           Control.Monad.Trans.Except    (ExceptT, runExceptT, throwE)
import           Control.Monad.Trans.Reader    (ReaderT, runReaderT)
import           Control.Monad.Trans.State.Strict (StateT, runStateT)
import           Data.Functor.Identity         (Identity (..))

-- ANCHOR: state-t
-- | A hand-written state transformer: the same shape as
-- @Control.Monad.Trans.State.StateT@.  Carrying @s@ in the result pair is the
-- whole definition; what makes it a monad is the threading in @>>=@.
newtype MyStateT s m a = MyStateT { runMyStateT :: s -> m (a, s) }

instance Functor m => Functor (MyStateT s m) where
    fmap f (MyStateT g) = MyStateT $ \s -> fmap (\(a, s') -> (f a, s')) (g s)

instance Monad m => Applicative (MyStateT s m) where
    pure a = MyStateT $ \s -> pure (a, s)
    MyStateT mf <*> MyStateT mx = MyStateT $ \s -> do
        (f, s1) <- mf s
        (x, s2) <- mx s1
        pure (f x, s2)

instance Monad m => Monad (MyStateT s m) where
    MyStateT mx >>= k = MyStateT $ \s -> do
        (x, s1) <- mx s
        runMyStateT (k x) s1
-- ANCHOR_END: state-t

-- ANCHOR: lift-t
-- | @lift@ for this transformer: run the inner action, keep the state as is.
liftT :: Monad m => m a -> MyStateT s m a
liftT ma = MyStateT $ \s -> do
    a <- ma
    pure (a, s)
-- ANCHOR_END: lift-t

-- ANCHOR: tick
tick :: Monad m => MyStateT Int m Int
tick = MyStateT $ \s -> pure (s, s + 1)

tickTwice :: MyStateT Int Maybe Int
tickTwice = do
    a <- tick
    b <- tick
    pure (a + b)

-- | The failure in the base monad discards the state: the pair never exists.
-- The trailing @tick@ is written to show that later steps never run.
failAfter :: MyStateT Int Maybe ()
failAfter = do
    _ <- tick
    liftT (Nothing :: Maybe ())
    _ <- tick
    pure ()
-- ANCHOR_END: tick

-- ANCHOR: lift-laws
liftLeftLawOn :: Int -> Bool
liftLeftLawOn s =
    runMyStateT (liftT (Just 7) :: MyStateT Int Maybe Int) s
        == runMyStateT (pure 7) s

liftRightLawOn :: Int -> Bool
liftRightLawOn s = runMyStateT lhs s == runMyStateT rhs s
  where
    m   = Just 3 :: Maybe Int
    k x = if x > 2 then Just (x * 10) else Nothing
    lhs = liftT (m >>= k)
    rhs = liftT m >>= (liftT . k)
-- ANCHOR_END: lift-laws

-- ANCHOR: rollback
-- | State sits inside the error: a failure throws the pair away,
-- so the increment is lost.
stackStateInside :: Either String ((), Int)
stackStateInside = runIdentity (runExceptT (runStateT action 0))
  where
    action :: StateT Int (ExceptT String Identity) ()
    action = do
        modify (+ 1)
        lift (throwE "boom")
-- ANCHOR_END: rollback

-- ANCHOR: keep
-- | The error sits inside the state: a failure keeps the state it reached.
stackErrorInside :: (Either String (), Int)
stackErrorInside = runIdentity (runStateT (runExceptT action) 0)
  where
    action :: ExceptT String (StateT Int Identity) ()
    action = do
        lift (modify (+ 1))
        throwE "boom"
-- ANCHOR_END: keep

-- ANCHOR: app-stack
type AppStack = ReaderT Int (StateT Int (Either String))

-- | Reader on the outside, then state, then error.  Reaching the error layer
-- takes two @lift@s.
appStack :: Either String (Int, Int)
appStack = runStateT (runReaderT app 10) 0

app :: AppStack Int
app = do
    r <- ask
    modify (+ r)
    s <- get
    if s > 100 then lift (lift (Left "too big")) else pure s
-- ANCHOR_END: app-stack

-- ANCHOR: mtl-style
-- | The same computation written against classes instead of a fixed stack.
mtlApp :: (MonadReader Int m, MonadState Int m, MonadError String m) => m Int
mtlApp = do
    r <- ask
    modify (+ r)
    s <- get
    if s > 100 then throwError "too big" else pure s
-- ANCHOR_END: mtl-style

-- | Instantiated at @ReaderT Int (StateT Int (Either String))@: state is the
-- outer layer, so a failure loses it.
mtlRun :: Either String (Int, Int)
mtlRun = runStateT (runReaderT mtlApp 10) 0

mtlRunFails :: Either String (Int, Int)
mtlRunFails = runStateT (runReaderT mtlApp 500) 0

-- | The same @mtlApp@ at @ReaderT Int (ExceptT String (StateT Int Identity))@:
-- the error is now outside the state, so the failure keeps it.
mtlRunFailsStateKept :: (Either String Int, Int)
mtlRunFailsStateKept = runIdentity (runStateT (runExceptT (runReaderT mtlApp 500)) 0)

-- ANCHOR: manual
-- | Two validated inputs and a counter, both threaded by hand: the counter
-- has to be carried through every @let@, and every step repeats the check.
manualCheck :: Int -> Int -> Either String (Int, Int)
manualCheck x y = do
    x' <- positive "x" x
    let n1 = 1
    y' <- positive "y" y
    let n2 = n1 + 1
    pure (x' + y', n2)

positive :: String -> Int -> Either String Int
positive name v
    | v < 0     = Left (name ++ " is negative")
    | otherwise = Right v
-- ANCHOR_END: manual

-- ANCHOR: counted
-- | The same pipeline with the counter inside a transformer: no @let@
-- threading, and the failure path is written once.
countedCheck :: Int -> Int -> Either String (Int, Int)
countedCheck x y = runMyStateT action 0
  where
    action :: MyStateT Int (Either String) Int
    action = do
        a <- step "x" x
        b <- step "y" y
        pure (a + b)

    step :: String -> Int -> MyStateT Int (Either String) Int
    step name v
        | v < 0     = liftT (Left (name ++ " is negative"))
        | otherwise = do
            _ <- tick
            pure v
-- ANCHOR_END: counted
