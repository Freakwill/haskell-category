# 第 12 章 并发与并行：async、STM、par

> 状态：试写稿 ｜ 目标 1.4 万字 ｜ 代码：`code/src/Ch12/Concurrency.hs`、`code/probes/Ch12/`

第 9、10 章处理的是"一个程序内部有哪些效应"，本章处理"几件事同时发生"。Haskell 把三件事分得很开：**并发**（concurrency）是结构问题——几段计算交替推进；**并行**（parallelism）是性能问题——几段计算真的同时跑；**副作用交错**是正确性问题——共享的可变状态怎么不丢更新。前两件可以只要一件，第三件一旦处理错，程序看起来是好的，结果是错的。

## 12.1 问题：一千个线程各加一

下面的程序起 1000 个线程，每个把一个共享计数器加 1：

```haskell
ref <- newIORef (0 :: Int)
-- 每个线程：x <- readIORef ref; writeIORef ref (x + 1)
```

`code/probes/Ch12/Race.hs` 编译成 `ghc -O2 -threaded -rtsopts`，用 `+RTS -N4` 连跑三次的实测输出：

```
940
944
956
```

三次都不一样，而且都不到 1000。原因不是线程没跑完（主线程收满了 1000 次完成信号），而是"读—改—写"三步不是一个整体：两个线程读到同一个 `x`，各写回 `x + 1`，一次更新就丢了。

💬 同一个文件用 `runghc` 跑，输出是 1000。这不说明程序正确，只说明单 capability 下 GHC 的绿线程恰好没有在这两步之间切换。**"我这边没复现"不是并发正确的证据**；正确性要靠机制，不靠调度运气。

## 12.2 机制

### 12.2.1 MVar：带锁的信箱

`MVar a` 是一个最多装一个值的盒子：`takeMVar` 取走（空了就等），`putMVar` 放进（满了就等），`readMVar` 只看不取。取走期间别人必须等，所以 `takeMVar` 与 `putMVar` 合起来就是一把锁；但"读—改—写"要写成一整段才有意义，库因此直接给了 `modifyMVar_`：

```haskell
{{#include ../code/src/Ch12/Concurrency.hs:mvar-counter}}
```

两点：`modifyMVar_` 把三步包成一体，别的线程插不进来；主线程用另一个 `MVar` 收满 n 次完成信号再读结果——没有这一步，主线程可能先读到一半的计数（12.4 节第四条是更小的版本）。

`forkIO` 起的是 GHC 运行时的**绿线程**，不是操作系统线程：成千上万个也很便宜，由运行时调度到少数几个 OS 线程上。并发结构因此可以按问题划分，不必按核数划分。

### 12.2.2 STM：可组合的事务

锁的问题在组合。两个各自正确的加锁操作接起来，可能死锁：线程甲先拿 A 再拿 B，线程乙先拿 B 再拿 A。锁的顺序是一条全局约定，任何一处破坏就出事，而类型系统看不见它。

**STM**（Software Transactional Memory）换了一个单位：不共享锁，共享 `TVar`，读写放进一个**事务**，由运行时保证整个事务要么全发生、要么全不发生。

**定义 12.1（事务与重试）**：`STM a` 是一段对 `TVar` 的读写描述，`atomically :: STM a -> IO a` 把它作为一次原子执行提交。`retry :: STM a` 放弃本次执行并阻塞，等到它读过的任何一个 `TVar` 发生变化再自动重试；`orElse :: STM a -> STM a -> STM a` 在第一个分支 `retry` 时试第二个。

```haskell
{{#include ../code/src/Ch12/Concurrency.hs:stm-transfer}}
```

转账的关键不在"扣款"这一行，而在 `retry`：钱不够时**不轮询、不挂锁**，事务自己睡下，别的线程一动账户它就醒。12.3 节的 `demoRetry` 是这个机制的实测。

📌 STM 的优势可以用第 9 章的语言说清：`STM` 是单子，`>>=` 把两段读写接成一段，**接完仍是一个原子事务**；`IO` 也是单子，但两段 `IO` 接起来并不保留原子性。可组合性来自单子的结构，原子性由运行时保证——两者各管一段，类型把前者写清楚，测试把后者钉住（12.3 节的断言就是"双向转账后总额不变"）。

`orElse` 与 `retry` 还给出另一种组合：两个"等待条件"可以写成 `waitPositive a \`orElse\` waitPositive b`，谁先满足就用谁。锁没有对应的写法。

### 12.2.3 par：并行只是建议

并行不改变语义，只改变耗时，因此接口也最简单：

```haskell
{{#include ../code/src/Ch12/Concurrency.hs:par-fib}}
```

`par` 告诉运行时"这个值可以拿去并行算"，`pseq` 强制当前线程先算另一个。它们不承诺真的并行：只有一个 capability 时，`par` 什么也没做，结果完全一样。断言 `parPair 20 = (6765, 10946)` 因此与并行度无关——**并行的正确性测试就是"结果与串行相同"**。

真正的提速要两件配合：编译加 `-threaded -rtsopts`，运行加 `+RTS -N4`。缺了前者，后者直接报错（12.4 节第三条）。

## 12.3 代码：四个可断言的演示

本章的四个演示都收在 `code/src/Ch12/Concurrency.hs`，断言在 `code/test/Spec.hs`：

```haskell
{{#include ../code/src/Ch12/Concurrency.hs:map-concurrently}}
```

`mapConcurrently` 是并发里最常用的形状：每个元素一个线程，各把结果放进自己的 `MVar`，主线程按原顺序取回。**顺序由取回的方式保证，不由线程的完成顺序保证**——这正是 `async` 包的 `mapConcurrently` 所做的事，本书手写一遍是为了看清信箱的位置。

`cabal test` 的实测输出：

```
Ch12 并发与 STM
  MVar 计数器收满 n 次信号后为 n [✔]
  并发 map 保持原顺序 [✔]
  双向转账后总额不变 [✔]
  retry 等到另一个线程写入 42 [✔]
  par 不改变结果 [✔]

120 examples, 0 failures
```

其中 `retry` 那条是真等：另一个线程 50 毫秒后才写入 42，主线程的 `atomically (waitPositive v)` 一直睡到那时。测试通过意味着重试机制真的发生了，而不是轮询碰巧撞上。

## 12.4 常见错误

**把 `readMVar` 与 `putMVar` 当作"读改写"。** 这不是竞争，是更直接的死锁：`readMVar` 不取走值，盒子仍是满的，`putMVar` 于是永远等下去。实测（`code/probes/Ch12/Deadlock.hs`，对空盒子 `takeMVar` 同理）：

```
Deadlock.hs: Uncaught exception ghc-internal:GHC.Internal.Exception.ErrorCall:

thread blocked indefinitely in an MVar operation
```

GHC 能查出"所有线程都在等"的情形并抛出这个异常，但它查不出两个锁交叉等待以外的所有问题，更查不出丢更新。要"读改写"，写 `modifyMVar_`。

**在 `atomically` 里做 IO。** 实测（`code/probes/Ch12/StmIO.hs`）：

```
error: [GHC-83865]
    • Couldn't match expected type: STM ()
                  with actual type: IO ()
    • In the first argument of ‘atomically’, namely ‘(print (1 :: Int))’
```

这不是限制过度，是事务的前提：事务可能重试若干次，里面的 IO（打印、发请求）无法撤销。**类型把"可重试的读写"与"不可撤销的动作"分开**，正是 STM 比锁可靠的原因之一。要打印，把结果带出 `atomically` 再打。

**忘了 `-threaded`。** 编译时不加，运行时用 `+RTS -N2` 的实测输出：

```
hello-rts: the flag -N2 requires the program to be built with -threaded
```

`forkIO` 不加 `-threaded` 也能跑（单 capability），所以错误要到用 `par` 或想加速时才暴露。工程里直接把 `-threaded -rtsopts` 写进 cabal 的 `ghc-options`。

**主线程先退出，子线程的话没说完。** 实测（`code/probes/Ch12/MainExit.hs`）：

```
主线程先走
```

`forkIO` 的子线程不阻止程序结束：`main` 返回，整个进程就走。要么像 12.2.1 节那样收完成信号，要么用 `async` 包的 `wait`，要么 `threadDelay`（只适合演示）。

## 12.5 练习

1. **实验**：把 `code/probes/Ch12/Race.hs` 分别用 `runghc`、`-threaded` 加 `+RTS -N1`、`+RTS -N4` 各跑三次，记录结果；解释为什么只有最后一种会丢更新。
2. **实现**：用 `MVar` 写一个容量为 1 的有界通道 `put1 :: MVar (Maybe a) -> a -> IO ()` 与 `take1`，说明它与 `Chan a` 的差别；再用它重写 `mapConcurrently`。
3. **实现**：给 `transfer` 加一条"总额不变"的检查：在同一事务里读两个账户并比较总额。说明为什么这个检查在 STM 里不需要额外加锁，在 MVar 版本里需要。
4. **组合**：用 `orElse` 写 `firstPositive :: TVar Int -> TVar Int -> STM Int`，并用两个延迟不同的写入线程验证"先满足的先返回"。
5. **分析**：`demoRetry` 里如果把 `waitPositive` 改成"不 retry、直接返回 0"，类型还成立吗？结果会怎样？用这一例说明 `retry` 与 `return 0` 在语义上的差别。
6. **并行**：把 `parPair` 改成对四个 Fibonacci 数两两 `par`，用 `+RTS -N1/-N2/-N4 -s` 各跑一次，比较 `SPARKS` 与总耗时；解释为什么 spark 数量不等于提速倍数。

## 参考文献

- **Marlow, Simon.** *Parallel and Concurrent Programming in Haskell*. O'Reilly, 2013. 绿线程、MVar、STM 与 `par` 的系统教材；12.2 节的分层与之一致。
- **Harris, Tim; Larus, James; Rajwar, Ravi.** *Transactional Memory*, 2nd ed. Morgan & Claypool, 2010. 事务内存的机制背景。
- **Harris, Tim; Marlow, Simon; Peyton Jones, Simon; Herlihy, Maurice.** "Composable Memory Transactions." *PPoPP 2005*. STM、`retry` 与 `orElse` 的原始论文；12.2.2 节的可组合性论证据此。
- **Peyton Jones, Simon.** "Beautiful Concurrency." 收录于 *Beautiful Code*, O'Reilly, 2007. STM 的教学式介绍。
- **`async`**（Hackage）：`async`、`wait`、`mapConcurrently` 的工业实现；12.3 节的手写版本对应它。
