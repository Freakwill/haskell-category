module Main where
import qualified Data.ByteString.Char8 as BS
main :: IO ()
main = do
    putStrLn $ "length \"你好\" = " ++ show (length "你好")
    putStrLn $ "BS.length (BS.pack \"你好\") = " ++ show (BS.length (BS.pack "你好"))
    putStrLn $ "逐字节: " ++ show (BS.unpack (BS.pack "你好"))
