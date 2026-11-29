module Main where
import Control.Monad.State (get)

bad :: IO Int
bad = get
