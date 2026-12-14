module Main where
import Control.Concurrent.MVar
main :: IO ()
main = newEmptyMVar >>= takeMVar >>= (print :: Int -> IO ())
