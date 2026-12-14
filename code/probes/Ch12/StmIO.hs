module Main where
import Control.Concurrent.STM
main :: IO ()
main = atomically (print (1 :: Int))
