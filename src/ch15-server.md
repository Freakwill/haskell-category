# 第 15 章 设计一个服务器

> 状态：试写稿 ｜ 目标 1.2 万字 ｜ 代码：`code/src/Ch15/`、`code/probes/Ch15/`

前面各章的函数都在进程内调用。本章把一个纯函数放到网络上：给它一个 socket、一个协议、一个路由表，再用第 12 章的 `forkIO` 让它同时接待多个连接。目标不是搭生产服务，而是把"服务器"拆到最小——**一个 accept 循环、每连接一个线程、一个从路径到响应的纯函数**。最后再看工业框架（wai/warp、scotty、servant）各自在这三层上加了什么。

## 15.1 问题：把函数放到网上

`route` 这样的函数本身是纯的：给一个路径，回一个状态码与正文。要变成服务，还差四件事：谁监听端口、谁接受连接、请求的字节怎么变成路径、响应怎么写回去。前两件是 IO 与并发，第三件是解析（第 14 章的主题），第四件是协议格式。

一个最小实现只需一个包：`network` 提供 socket，`base` 提供线程，HTTP 只取它的请求行与响应头——不用框架，才能看清框架替我们做了什么。

## 15.2 机制：三层与一条并发线

**传输层**：socket 的固定四步——`socket`、`bind`、`listen`、`accept`。`accept` 每返回一次，就多一个连接；主线程必须立刻回去等下一个，否则后来的连接排队。

**协议层**：HTTP/1.0 的请求第一行是 `GET /health HTTP/1.1`，响应是状态行加若干头、空行、正文。本章只解析请求行，只写 `Content-Type`、`Content-Length`、`Connection: close` 三个头。

**应用层**：路由是纯函数 `String -> (Int, String)`。这一层不碰 IO，因此可以直接进 hspec。

**并发**来自第 12 章：每接受一个连接就 `forkIO`，处理过程互不等待。这与第 12 章的 `mapConcurrently` 是同一个形状——每个任务一个线程，差别只在任务来自 socket 而不是列表。

📌 这条分层正好是全书主线的回收：路由是纯函数（第 1–3 章），解析是消去规则（第 14 章），accept 循环是 IO 的顺序组合（第 9 章），每连接一线程是并发（第 12 章），打包成可执行程序是 cabal（第 11 章）。服务器不是新主题，是它们的交点。

### 15.2.1 路由即类型：工业框架加在哪一层

手写 `route` 用字符串匹配，路径写错要到运行时才暴露。工业框架的差别主要就在应用层（表 15.1）：

| 方案 | 路由的写法 | 路径写错何时暴露 | 本章对应物 |
|---|---|---|---|
| 手写 `route` | 字符串匹配 | 运行时，404 | `route :: String -> (Int, String)` |
| scotty | 声明式 DSL，`get "/health"` | 运行时 | 同一层，写法更短 |
| wai / warp | 请求到响应的函数，框架不管路由 | 运行时 | 传输与协议层被接管 |
| servant | 路由写在**类型**里，`"health" :> Get '[PlainText] String` | 编译期 | 路由表本身成为类型 |

servant 的方向与第 4 章一致：把约束从文档搬进类型。路径、方法、返回类型都进了类型之后，处理函数写错签名就编译不过，文档与客户端代码还能从同一个类型生成。代价是类型级编程的复杂度；本章先用手写版本，是为了看清那层类型要表达的是什么。

## 15.3 代码

### 15.3.1 纯函数：解析、路由、响应

```haskell
{{#include ../code/src/Ch15/Server.hs:parse}}
```

```haskell
{{#include ../code/src/Ch15/Server.hs:route}}
```

```haskell
{{#include ../code/src/Ch15/Server.hs:response}}
```

这三个函数都在 hspec 里有断言（解析、非法请求行、200、404、`Content-Length` 各一条），因为它们不碰 IO，测试不需要起服务器。

### 15.3.2 IO：accept 循环与单连接处理

```haskell
{{#include ../code/src/Ch15/Server.hs:serve}}
```

```haskell
{{#include ../code/src/Ch15/Server.hs:handle}}
```

`handleConn` 里有一处刻意的简化：`recv` 只读一次。它对小请求够用，但不是协议保证——15.4 节第二条。

### 15.3.3 打包与验收

可执行程序按第 11 章的格式加进 cabal，`-threaded -rtsopts` 是第 12 章的要求：

```cabal
executable book-server
    hs-source-dirs:   src
    main-is:          Ch15/Main.hs
    other-modules:    Ch15.Server
    build-depends:    base, bytestring, network, haskell-book
    default-language: GHC2021
    ghc-options:      -Wall -threaded -rtsopts
```

`cabal run book-server` 起在 127.0.0.1:8123，两次 curl 的实测输出：

```
$ curl -i http://127.0.0.1:8123/health
HTTP/1.0 200 OK
Content-Type: text/plain; charset=utf-8
Content-Length: 3
Connection: close

ok
```

```
$ curl -i http://127.0.0.1:8123/nope
HTTP/1.0 404 Not Found
Content-Type: text/plain; charset=utf-8
Content-Length: 10
Connection: close

not found
```

`cabal test` 的实测输出（含第 11、12 章的断言）：

```
Ch15 最小 HTTP 服务器
  请求行解析出方法与路径 [✔]
  非法请求行被拒绝 [✔]
  路由：/health 返回 200 [✔]
  未知路径返回 404 [✔]
  响应带 Content-Length [✔]

125 examples, 0 failures
```

### 15.3.4 把本地服务暴露到外网

`serve` 绑定的是 `127.0.0.1`，只有本机能访问。给别人演示、接第三方 webhook、用手机访问，都需要一个公网入口。最省事的办法是**临时隧道**：本机主动向中继发起连接，中继分配一个公网域名，把请求转发回本机——不需要有公网 IP，也不需要改路由器。

**localtunnel**（Node 包，免注册）。两个终端：

```
$ cabal run book-server               # 终端 1：起在 127.0.0.1:8123
$ npx --yes localtunnel --port 8123   # 终端 2
your url is: https://dirty-birds-tell.loca.lt
```

拿到域名后，从任何地方访问的都是同一个 Haskell 进程。公网 curl 的实测输出：

```
$ curl -i https://dirty-birds-tell.loca.lt/health
HTTP/1.1 200 OK
content-type: text/plain; charset=utf-8
content-length: 3

ok
```

状态行、正文与 15.3.3 节本机访问时一致；响应里另有中继加的头（`x-robots-tag`、`x-localtunnel-agent-ips` 等，此处略去），它们是流量经过中继的证据。

**cloudflared** 是同一思路的另一种实现，临时隧道同样免注册：

```
$ brew install cloudflared
$ cloudflared tunnel --url http://127.0.0.1:8123
```

输出里会出现 `https://<随机串>.trycloudflare.com`，用法与 localtunnel 相同（本机未安装，此条未实测）。长期服务则应改用命名隧道加自己的域名，需要 Cloudflare 账号与 DNS 配置，超出本章范围。

⚠️ 隧道解决的是**可达性**，不是安全性。四条必须记住：

- 知道域名的人都能访问，本章的服务器没有任何认证；不要把真实数据或未授权的文件挂在后面。
- 域名随机、每次启动都变，只适合演示与联调。
- HTTPS 只到中继为止，中继能看到明文请求与响应。
- 15.4 节的问题（分包、关闭、长度、编码）一个都不会因为加了隧道而消失。

## 15.4 常见错误

**`Content-Length` 按字符数写，正文用 Char8 打包。** 本章的 `renderResponse` 只适用于 ASCII 正文，注释里已标明。中文会同时错两处：长度与内容。实测（`code/probes/Ch15/Char8.hs`）：

```
length "你好" = 2
BS.length (BS.pack "你好") = 2
逐字节: "`}"
```

"你好"是 2 个字符、6 个 UTF-8 字节；`Data.ByteString.Char8.pack` 不是 UTF-8 编码，它把每个字符按 256 取模，内容也坏了。正确做法是把正文改成 `Text`，用 `Data.Text.Encoding.encodeUtf8` 编码，`Content-Length` 取编码后的 `BS.length`。

**把一次 `recv` 当成完整请求。** TCP 是字节流：请求行可能被拆到两次 `recv` 里，也可能和后面的头挤在一次里。本章只取第一次读到的第一行，是演示级的简化；真实服务器要循环读到 `

`，并按 `Content-Length` 读正文。

**忘了 `close`。** 每连接一个线程，线程结束不等于连接关闭；不 `close`，文件描述符随连接数增长。生产代码用 `bracket` 把 `accept` 与 `close` 配成一对，异常时也关。

**cabal 警告 `-Wmissing-home-modules`。** 第一次写 `executable` 段时的实测：

```
These modules are needed for compilation but not listed in your .cabal file's
other-modules for ‘haskell-book-0.1.0.0-inplace-book-server’ :
    Ch15.Server
```

模块在库里是 `exposed-modules`，但可执行段是另一个编译单元，自己的 `other-modules` 也要列。这不是错误，是第 11 章那句"哪些名字我负责维护"在可执行程序上的重复。

## 15.5 练习

1. **实现**：给路由加 `/echo/<word>`，返回该单词；用 `parseRequestLine` 与路径拆分完成，并补两条 hspec 断言。
2. **健壮性**：把 `handleConn` 改成循环读取直到见到 ` `，再解析请求行；说明这一改动消除了哪一类错误。
3. **资源**：用 `bracket` 重写 `serve` 的连接部分，使异常时连接也被关闭；指出异常可能发生在哪几行。
4. **编码**：按 15.4 节第一条把正文改成 `Text` 并正确计算 `Content-Length`，加一条中文路由 `/hello`，用 curl 验收。
5. **并发**：用第 12 章的 `mapConcurrently` 同时发 20 个请求，断言全部得到 200；解释为什么服务器不需要为此改动。
6. **联调**：用 localtunnel 或 cloudflared 把 `book-server` 暴露到外网，从另一台设备访问 `/health`，记录中继新增的响应头，并说明它们是谁加的、为什么本机的响应里没有。
7. **类型化**：把手写路由表写成 `servant` 的 `type API = "health" :> Get '[PlainText] String`（不要求编译，查文档即可），并列出它相比 `route` 多保证了什么、少保证了什么。

## 参考文献

- **RFC 9112.** *HTTP/1.1*. 2022. 请求行、状态行与 `Content-Length` 的格式；15.2 节的协议层以此为准（本章只实现其子集）。
- **`network`**（Hackage）：`Network.Socket` 与 `Network.Socket.ByteString`。`socket`/`bind`/`listen`/`accept`、`recv`/`sendAll` 的签名（15.3 节）。
- **Marlow, Simon.** *Parallel and Concurrent Programming in Haskell*. O'Reilly, 2013. 每连接一线程的服务器结构（15.2 节）。
- **wai / warp、scotty、servant**（各自 Hackage 文档）。15.2.1 节的分层对照；servant 的类型级路由见 servant 官方教程。
