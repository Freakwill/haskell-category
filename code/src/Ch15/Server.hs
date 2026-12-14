-- | 第 15 章：最小 HTTP 服务器。纯函数（解析、路由、响应）与 IO 分开。
module Ch15.Server
    ( parseRequestLine
    , route
    , renderResponse
    , serve
    , handleConn
    ) where

import           Control.Concurrent        (forkIO)
import           Control.Monad             (forever)
import qualified Data.ByteString.Char8     as BS
import           Network.Socket
import           Network.Socket.ByteString (recv, sendAll)

-- ANCHOR: parse
-- | 请求行形如 "GET /health HTTP/1.1"，只取方法与路径。
parseRequestLine :: String -> Maybe (String, String)
parseRequestLine line = case words line of
    [method, path, _version] -> Just (method, path)
    _                        -> Nothing
-- ANCHOR_END: parse

-- ANCHOR: route
-- | 路由：路径到状态码与正文的纯函数。
route :: String -> (Int, String)
route "/"       = (200, "haskell-book\n")
route "/health" = (200, "ok\n")
route _         = (404, "not found\n")
-- ANCHOR_END: route

-- ANCHOR: response
-- | HTTP/1.0 响应。正文是 ASCII 时 length 才等于字节数，中文要另算（见练习 4）。
renderResponse :: Int -> String -> BS.ByteString
renderResponse status body = BS.pack $ concat
    [ "HTTP/1.0 ", show status, " ", reason, "\r\n"
    , "Content-Type: text/plain; charset=utf-8\r\n"
    , "Content-Length: ", show (length body), "\r\n"
    , "Connection: close\r\n\r\n"
    , body
    ]
  where
    reason = if status == 200 then "OK" else "Not Found"
-- ANCHOR_END: response

-- ANCHOR: serve
-- | accept 循环：每接受一个连接就 fork 一个线程，主线程立刻回去等下一个。
serve :: PortNumber -> IO ()
serve port = do
    addr : _ <- getAddrInfo (Just defaultHints { addrSocketType = Stream })
                            (Just "127.0.0.1") (Just (show port))
    sock <- socket (addrFamily addr) (addrSocketType addr) (addrProtocol addr)
    setSocketOption sock ReuseAddr 1
    bind sock (addrAddress addr)
    listen sock 16
    forever $ do
        (conn, _) <- accept sock
        _ <- forkIO (handleConn conn)
        pure ()
-- ANCHOR_END: serve

-- ANCHOR: handle
-- | 一个连接：读一次，取请求行，回响应，关闭。
handleConn :: Socket -> IO ()
handleConn conn = do
    raw <- recv conn 4096
    let firstLine = takeWhile (/= '\r') (BS.unpack raw)
        (status, body) = case parseRequestLine firstLine of
            Just ("GET", path) -> route path
            _                  -> (400, "bad request\n")
    sendAll conn (renderResponse status body)
    close conn
-- ANCHOR_END: handle
