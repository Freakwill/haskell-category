module Main where
import Control.Monad.Trans.Class (lift)
import Control.Monad.Trans.Except (ExceptT, throwE)
import Control.Monad.Trans.State.Strict (StateT, runState)
import Data.Functor.Identity (Identity)

action :: StateT Int (ExceptT String Identity) ()
action = lift (throwE "boom")

bad :: (Either String (), Int)
bad = runState action 0
