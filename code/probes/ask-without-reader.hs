module Main where
import Control.Monad.Trans.Reader (ask)
import Control.Monad.Trans.State.Strict (StateT)
import Data.Functor.Identity (Identity)

bad :: StateT Int Identity Int
bad = ask
