-- | 第 12 章：MVar、STM 与 par。IO 演示与可测的纯函数分开。
module Ch12.Concurrency
    ( countWithMVar
    , mapConcurrently
    , transfer
    , demoTransfer
    , waitPositive
    , demoRetry
    , fib
    , parPair
    ) where

import           Control.Concurrent      (forkIO, newEmptyMVar, putMVar, takeMVar,
                                          threadDelay)
import           Control.Concurrent.MVar (modifyMVar_, newMVar, readMVar)
import           Control.Concurrent.STM  (STM, TVar, atomically, newTVarIO,
                                          readTVar, readTVarIO, retry, writeTVar)
import           Control.Monad           (forM, forM_, replicateM)
import           GHC.Conc                (par, pseq)

-- ANCHOR: mvar-counter
-- | 正确的共享计数器：读改写三步在 modifyMVar_ 里是一个整体；
-- 每个线程结束时报告一次，主线程收满 n 次再读结果。
countWithMVar :: Int -> IO Int
countWithMVar n = do
    ref <- newMVar 0
    done <- newEmptyMVar
    forM_ [1 .. n] $ \_ -> forkIO $ do
        modifyMVar_ ref (pure . (+ 1))
        putMVar done ()
    replicateM n (takeMVar done)
    readMVar ref
-- ANCHOR_END: mvar-counter

-- ANCHOR: map-concurrently
-- | 并发 map：每个元素一个线程，结果按原顺序收回。
mapConcurrently :: (a -> IO b) -> [a] -> IO [b]
mapConcurrently f xs = do
    slots <- forM xs $ \x -> do
        slot <- newEmptyMVar
        _ <- forkIO (f x >>= putMVar slot)
        pure slot
    mapM takeMVar slots
-- ANCHOR_END: map-concurrently

-- ANCHOR: stm-transfer
-- | 转账：两个账户的读改写在一个 STM 事务里，要么都发生，要么都不发生。
transfer :: TVar Int -> TVar Int -> Int -> STM ()
transfer from to amount = do
    balance <- readTVar from
    if balance < amount
        then retry                      -- 钱不够：等，账户变动后自动重试
        else do
            writeTVar from (balance - amount)
            b <- readTVar to
            writeTVar to (b + amount)

-- | 两个方向各转一次；总额不变是断言的主题。
demoTransfer :: IO (Int, Int)
demoTransfer = do
    a <- newTVarIO 100
    b <- newTVarIO 0
    atomically (transfer a b 30)
    atomically (transfer b a 10)
    x <- readTVarIO a
    y <- readTVarIO b
    pure (x, y)
-- ANCHOR_END: stm-transfer

-- ANCHOR: retry
-- | 等到账户里出现正数才返回；条件不满足就 retry，不占用 CPU。
waitPositive :: TVar Int -> STM Int
waitPositive v = do
    x <- readTVar v
    if x > 0 then pure x else retry

-- | 另一个线程 50 毫秒后写入，主线程在 atomically 里等着。
demoRetry :: IO Int
demoRetry = do
    v <- newTVarIO 0
    _ <- forkIO (threadDelay 50000 >> atomically (writeTVar v 42))
    atomically (waitPositive v)
-- ANCHOR_END: retry

-- ANCHOR: par-fib
fib :: Int -> Int
fib n = if n < 2 then n else fib (n - 1) + fib (n - 2)

-- | par 只提出建议：左边交给运行时去并行，右边由当前线程算。
parPair :: Int -> (Int, Int)
parPair n = a `par` (b `pseq` (a, b))
  where
    a = fib n
    b = fib (n + 1)
-- ANCHOR_END: par-fib
