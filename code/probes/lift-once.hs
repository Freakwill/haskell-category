module Main where
import Control.Monad.Trans.Class (lift)
import Control.Monad.Trans.Except (ExceptT)
import Control.Monad.Trans.Reader (ReaderT)
import Control.Monad.Trans.State.Strict (StateT)
import Data.Functor.Identity (Identity)

type App = ReaderT Int (StateT Int (Either String))

bad :: App ()
bad = do
    lift (Left "too big")
