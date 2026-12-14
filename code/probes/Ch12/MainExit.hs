module Main where
import Control.Concurrent
main :: IO ()
main = do
    _ <- forkIO (threadDelay 200000 >> putStrLn "子线程说完了")
    putStrLn "主线程先走"
