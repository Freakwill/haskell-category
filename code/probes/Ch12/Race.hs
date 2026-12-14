module Main where
import Control.Concurrent
import Control.Monad
import Data.IORef

main :: IO ()
main = do
    ref <- newIORef (0 :: Int)
    done <- newEmptyMVar
    forM_ [1 .. 1000] $ \_ -> forkIO $ do
        x <- readIORef ref
        writeIORef ref (x + 1)
        putMVar done ()
    replicateM 1000 (takeMVar done)
    readIORef ref >>= print
