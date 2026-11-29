# 第 10 章 单子变换器与 mtl

> 状态：第一稿 ｜ 目标 1.4 万字 ｜ 代码：`code/src/Ch10/Transformers.hs`

第 9 章每种单子只解决一种效应：`Maybe` 处理失败，列表处理多结果，`StateM` 处理状态，
`Either e` 处理短路错误。真实程序很少只要一种。校验表单要同时报告错误与"已处理几条"；
求值器要读变量表、写日志、改状态、还要能报错。把这些手写叠加起来，类型会一层层变形，
而且每换一种组合都要重写一遍 `>>=` 的逻辑。

本章给出两层答案。第一层是**变换器**（monad transformer）：它不复合已有的单子，而是
给任意单子"加一层"，加一次是一个单子，可以加第二次、第三次。第二层是 `mtl`：代码按
**能力**（`MonadState`、`MonadReader`、`MonadError`……）书写，不去指名具体是哪一层，
把层序留给调用点的类型。代价是层序变成语义的一部分，这一节必须写清楚。

## 10.1 问题：第三个效应

### 10.1.1 两种效应叠加

先看两种效应的叠加：既可能失败，又要记一个计数器（"已经处理了几条"）。

只有失败时，类型是 `Either String a`；只有状态时，类型是 `s -> (a, s)`。两者都要，
手工的办法是把状态放进元组、把失败交给 `Either`，于是每一步都在 `let` 里搬运计数器：

```haskell
{{#include ../code/src/Ch10/Transformers.hs:manual}}
```

`manualCheck 3 4` 得 `Right (7, 2)`：两个输入都合法，和是 7，处理了两条。`n1`、`n2`
这两处 `let` 就是手工线程化的痕迹——它们与业务无关，只是把计数器从一步搬到下一步。
输入为负时 `positive` 返回 `Left`，`do` 块在 `Either` 上短路，这层逻辑倒是自动的。

计数器多一处，就多一处 `let`；再加第三种效应（日志、环境），元组要再加一项，函数签名
跟着变，所有搬运点都要改。这不是代码量的问题，是**类型形状随效应个数变形**的问题。
表 10.1 列出五种常见效应的手写形状，以及换成变换器之后的形状。

| 效应 | 手写类型 | 变换器 | 变换器里的类型 |
|---|---|---|---|
| 失败 | `Maybe a` | `MaybeT` | `m (Maybe a)` |
| 短路错误 | `Either e a` | `ExceptT e` | `m (Either e a)` |
| 状态 | `s -> (a, s)` | `StateT s` | `s -> m (a, s)` |
| 环境 | `r -> a` | `ReaderT r` | `r -> m a` |
| 日志 | `(a, w)` | `WriterT w` | `m (a, w)` |

两栏并排看，规律很清楚：手写版本把内层效应固定死（`s -> (a, s)` 里的 `s ->`、`Either e a`
里的 `Either e` 都写定了），变换器版本留一个空洞 `m`，让内层效应后填。

### 10.1.2 为什么不能直接复合两个单子

自然的想法是：既然 `Either String` 与状态单子都是单子，把它们复合即可。但复合得到的
类型构造子一般**不是**单子：复合层的单位与乘法拼不出来。具体地说，若
$m, n$ 都是单子，则 $m \circ n$ 的乘法需要把 $m\,n\,m\,n$ 变成 $m\,n$，而这一步要交换
中间那两层 $n\,m$，需要一张自然变换 $n\,m \Rightarrow m\,n$，而这样的自然变换并不
总是存在。没有它，就没有 `join`。

所以"给单子加一层"不能靠复合已有的单子，只能靠变换器：变换器对**每个**单子都指定
新的一层结构，且这一层与内层的顺序是固定的。这也是为什么效应顺序在 Haskell 里是
语义的一部分，而不是书写习惯——10.4 节会看到一个具体的后果。

## 10.2 数学：变换器是什么

### 10.2.1 定义

**定义 10.1（单子变换器）** 设 $\mathcal{C}$ 是范畴。$\mathcal{C}$ 上的**单子变换器**
（monad transformer）是一个对应 $T$，把 $\mathcal{C}$ 上的每个单子 $m$ 变成 $\mathcal{C}$
上的单子 $Tm$，并给每个 $m$ 一个自然变换

$$\mathrm{lift} \colon m \Rightarrow Tm,$$

要求 $\mathrm{lift}$ 是**单子同态**（monad morphism）：它把 $m$ 的单位送到 $Tm$ 的单位，
并把 $m$ 的结合送到 $Tm$ 的结合。把这句话写成等式，就是下面的定理 10.1。记号沿用
第 9 章：$\eta$ 是单位，$\triangleright$ 是单子的结合（Kleisli 求值）。

**定理 10.1（`lift` 是单子同态）** 对任意 $u \colon a$、$x \colon m\,a$ 与
$k \colon a \to m\,b$：

$$\mathrm{lift}(\eta\,u) = \eta\,u, \qquad
\mathrm{lift}(x \triangleright k) = \mathrm{lift}\,x \triangleright (\mathrm{lift} \circ k).$$

右式的读法值得停一下：左边先把 $m$ 上的两步接起来、再整体抬进 $Tm$；右边先分别抬进
$Tm$、再在 $Tm$ 上接。定理说这两条路一样——这正是"抬升不改变运算"的精确含义。在
Haskell 里它就是两条测试断言，例 10.3 会实测。

### 10.2.2 `StateT` 的形状

**定义 10.2（`StateT`）** 对固定的状态类型 $s$，定义

$$(T\,m)\,a = s \to m\,(a \times s).$$

按函子复合的写法，$Tm = (s \to) \circ m \circ (\times s)$：先给值配一个状态
（$(\times s)$），再交给内层单子 $m$，最后变成"等一个初始状态"的函数（$(s \to)$）。
三层都是函子，所以 $Tm$ 首先是一个函子；`fmap` 只碰第一个分量，状态原样传下去。

$m$ 原有的效应没有被删除，只是被包在里面：$s \to$ 在最外层，$m$ 在中间，$(\times s)$
在最内层。这个顺序正是 10.1.2 节说的"效应顺序固定"。

**定理 10.2（`StateT` 把单子变成单子）** 若 $m$ 是单子，则 $Tm$ 是单子，其单位与结合为

$$\eta\,u = \lambda s.\ \eta_m\,(u, s), \qquad
(x \triangleright k)\,s = (x\,s) \triangleright_m
\bigl(\lambda (a, s').\ k\,a\,s'\bigr),$$

其中右边的 $\triangleright_m$ 是 $m$ 的结合。关键在于状态要**顺序**穿过 $m$ 的效应：
先执行 $x$，取得它的结果与中间状态 $s'$，再把 $s'$ 交给 $k$。这也是为什么 `StateT` 的
`Monad` 实例要求内层 `m` 是 `Monad`，而不只是 `Functor`。

💬 定义 10.1 里的"每个单子"是必要条件，不是措辞上的让步。若变换器只对某几个单子成立，
叠第二层时就没有可用的单子可套。`MaybeT`、`ExceptT`、`StateT`、`ReaderT`、`WriterT`
都对任意单子成立，所以能任意叠。

📌 变换器不减少能力，只**增加**一层。`StateT s m` 里既能用 `m` 的一切（经 `lift`），
也能用状态；反过来，`m` 里看不见状态。方向只有一个，与 `lift` 的方向一致。

## 10.3 手写一个 `StateT`

标准库的 `StateT` 在 `transformers` 包里，实现只有十几行。重写一遍是理解它的直接
方式，也能看清 `lift` 的定义为何如此。

```haskell
{{#include ../code/src/Ch10/Transformers.hs:state-t}}
```

`Functor` 只要求内层是 `Functor`：`fmap` 在 `m` 的返回值上作用一次，状态不动。
`Applicative` 与 `Monad` 要求内层是 `Monad`：状态必须按顺序穿过 `m` 的效应。
`>>=` 的要点只有一处：`runMyStateT (k x) s1`，前一步交出的状态成为后一步的输入。

`lift` 只有三行：

```haskell
{{#include ../code/src/Ch10/Transformers.hs:lift-t}}
```

执行一次内层动作，状态原样返回。它满足定理 10.1 的两条等式，因为"原样返回"不改变
任何东西；例 10.3 在有限输入上核对。

### 10.3.1 计数器与失败

**例 10.1（把 10.1 节的计数器搬进变换器）** 同一件事，改写成 `MyStateT Int (Either String)`：

```haskell
{{#include ../code/src/Ch10/Transformers.hs:counted}}
```

`countedCheck 3 4` 得 `Right (7, 2)`，与 `manualCheck 3 4` 相同；`countedCheck (-1) 4`
得 `Left "x is negative"`，也与手写版相同。差别在代码里没有 `n1`、`n2`：计数器由
`tick` 自己推进，失败由 `liftT (Left …)` 抛出，两条路都只写一次。测试把两个版本的
相等写成断言，成功与失败四条输入都过。

### 10.3.2 状态随失败一起消失

**例 10.2（失败时状态去哪了）** 状态的载体是 `(a, s)` 这个配对。若内层单子在返回
配对之前失败，配对根本不存在，状态也就无从谈起：

```haskell
{{#include ../code/src/Ch10/Transformers.hs:tick}}
```

`runMyStateT tickTwice 0` 得 `Just (1, 2)`：第一个 `tick` 读到 0、写下 1，第二个读到 1、
写下 2，两次返回值之和为 1。`runMyStateT failAfter 0` 得 `Nothing`——不是
`Just ((), 2)`。最后一个 `tick` 与末尾的 `pure ()` 都没有执行。

这条性质有时正是想要的（失败即整段作废），有时不是（日志、已扣的额度要保留）。
想让状态活下来，就得把状态放到错误的外层，见 10.4.2 节。

### 10.3.3 两条律的可执行核对

**例 10.3（`lift` 的两条律）** 定理 10.1 的两条等式在 Haskell 里可以逐点比较：

```haskell
{{#include ../code/src/Ch10/Transformers.hs:lift-laws}}
```

`liftLeftLawOn` 核对 $\mathrm{lift}(\eta\,u) = \eta\,u$：两边都是 `MyStateT Int Maybe Int`，
在一个初始状态下执行一次再比较。`liftRightLawOn` 核对右式：左边先把 `Just 3` 与 `k` 在
`Maybe` 上接起来再抬升，右边先抬升再在 `MyStateT` 上接。测试在 `0` 与 `7` 上返回
`True`。

与第 7、8、9 章的检查一样，这不能代替证明。证明是逐项代入：`lift` 只是
`\s -> do a <- ma; pure (a, s)`，两条等式都归结为"`do` 块原样传值"。

## 10.4 `mtl`：按能力而不是按层写代码

手写 `lift` 的麻烦在层数一多就显现：三层栈里访问最内层的错误要写 `lift (lift …)`，
而且一旦调整层序，所有 `lift` 的层数都要改。`mtl` 的做法是给每种能力一个类，代码只
要求能力存在，具体在第几层由类型决定。

**定义 10.3（能力类）** `mtl` 为每种常见效应提供一个类：

```haskell
class Monad m => MonadState s m | m -> s where
    get :: m s
    put :: s -> m ()
class Monad m => MonadReader r m | m -> r where
    ask   :: m r
    local :: (r -> r) -> m a -> m a
class Monad e => MonadError e m | m -> e where
    throwError :: e -> m a
    catchError :: m a -> (e -> m a) -> m a
class (Monad m, Monoid w) => MonadWriter w m | m -> w where
    tell   :: w -> m ()
    listen :: m a -> m (a, w)
```

`| m -> s` 是函数依赖：同一个栈对同一能力只有一种解释。没有它，`get` 的状态类型就
无法从栈推出，调用点会报类型歧义。每个变换器都给出这些类的实例，且实例是**透传**的：
`ReaderT r m` 也有 `MonadState s` 实例，条件是 `m` 有。

### 10.4.1 同一段代码，两种栈

先用 `lift` 写一个三层栈，再写同一件事的 `mtl` 版本：

```haskell
{{#include ../code/src/Ch10/Transformers.hs:app-stack}}
```

```haskell
{{#include ../code/src/Ch10/Transformers.hs:mtl-style}}
```

两个版本的差别只在到达错误层的方式：手写版要 `lift (lift (Left …))`，`mtl` 版直接
`throwError`。`mtlApp` 只说明了三件事——要读一个 `Int`、要一个 `Int` 状态、要能抛
`String` 错误——至于三者谁在外层，由调用点的栈决定。

### 10.4.2 层序就是语义

同一段 `mtlApp` 在两个栈上运行，失败时的结果不同。这是本章最要紧的一点。下面两段
把差别压成最小：一段让状态在错误的内层，一段反过来。

```haskell
{{#include ../code/src/Ch10/Transformers.hs:rollback}}
```

```haskell
{{#include ../code/src/Ch10/Transformers.hs:keep}}
```

表 10.2 是实测结果。

| 栈 | 运行方式 | 第 500 号输入的结果 |
|---|---|---|
| `ReaderT Int (StateT Int (Either String))` | `runStateT (runReaderT … 500) 0` | `Left "too big"`，状态随失败消失 |
| `ReaderT Int (ExceptT String (StateT Int Identity))` | `runStateT (runExceptT (runReaderT … 500)) 0` | `(Left "too big", 500)`，状态留下 |

用 10.4.1 节的两个最小版本能看清机制。`stackStateInside` 的类型是
`StateT Int (ExceptT String Identity) ()`，`runExceptT` 在 `runStateT` 的**里面**：
失败发生在状态交出配对之前，于是 `runExceptT` 只拿到 `Left "boom"`，`(a, s)` 整个
不存在。`stackErrorInside` 反过来，`runExceptT` 在 `runStateT` 的**外面**：失败发生
时状态已经写进底层，`runStateT` 照常交出 `(Left "boom", 1)`。

📌 读栈的口诀：**`run` 由外向内，外层先执行，外层决定内层是否被丢弃。** `StateT`
在内、`ExceptT` 在外，状态留下；`ExceptT` 在内、`StateT` 在外，状态丢失。两者都合法，
选哪个取决于业务：扣款、计数这类"发生过就不能撤销"的效应要放在错误的外层；临时草稿
放在内层，失败时整段作废。

💬 这也是为什么"把 `Either` 换成 `MaybeT`"不是纯重构：换层就换语义。第 8 章的
`Validation` 与 `ExceptT` 的分歧是同一件事的另一种表现——累积还是短路，取决于用
`<*>` 还是 `>>=`，而层序决定用的是哪一个。

### 10.4.3 三个包与一条替代路线

`transformers` 只提供变换器本身，`mtl` 在其上加能力类，两者可以只用其一。只用
`transformers` 时，代码里到处是 `lift`，层数一多就不可读；只用 `mtl` 时，代码按
能力书写，层序由调用点的栈决定。另一条路线是 **`ReaderT` 设计模式**：只用一层
`ReaderT Env IO` 存放依赖，其余效应留在 `IO` 里，不引入 `mtl`。它在中小型项目里
减少了层数，代价是失去按能力书写的类型约束。

变换器与**代数效应**（algebraic effects）是组织效应的两种方式：前者固定层序，后者
把效应作为运算交给处理器，顺序由处理器的嵌套决定。两者的对应与差异见章末
Schrijvers 等人的论文。

真实项目的栈通常写成一行 `type App = ReaderT Env (StateT S (ExceptT E IO))`。第 11
章把这行放进 cabal 工程，第 15 章在它上面搭服务器。

## 10.5 常见错误

**少一层 `lift`。** 三层栈里访问最内层的错误，只写一次 `lift` 会得到：

```
probes/lift-once.hs:12:11: error: [GHC-83865]
    • Couldn't match type: Either String
                     with: StateT Int (Either String)
      Expected: StateT Int (Either String) ()
        Actual: Either String ()
    • In the first argument of ‘lift’, namely ‘(Left "too big")’
```

报错里的两个类型就是"还差一层"：`lift` 只剥掉了一层 `ReaderT`，剩下的一层 `StateT`
没有被剥。要么写 `lift (lift …)`，要么改用 `mtl` 的 `throwError`。

**在没有 `StateT` 的栈里用 `get`。** `mtl` 的类只是接口，实例要靠变换器提供：

```
probes/no-monadstate.hs:5:7: error: [GHC-39999]
    • No instance for ‘Control.Monad.State.Class.MonadState Int IO’
        arising from a use of ‘get’
```

`IO` 不是状态单子，也没有"状态"这一层。"用 `mtl` 就能在任何地方读写状态"是误解：
状态必须真的在栈里。

**用 `runState` 运行带内层效应的 `StateT`。** `runState` 只对基座为 `Identity` 的
`State` 有效：

```
probes/runstate-on-m.hs:11:16: error: [GHC-83865]
    • Couldn't match type ‘ExceptT String Identity’ with ‘Identity’
      Expected: Control.Monad.Trans.State.Strict.State
                  Int (Either String ())
        Actual: StateT Int (ExceptT String Identity) ()
```

基座不是 `Identity` 时要用 `runStateT`，再逐层 `run` 内层。

**在只有状态的栈里 `ask`。** 同一类错误的另一种形态：

```
probes/ask-without-reader.hs:7:7: error: [GHC-83865]
    • Couldn't match expected type: StateT Int Identity Int
                  with actual type: Control.Monad.Trans.Reader.ReaderT r0 m0 r0
```

`ask` 的类型是"某个 `MonadReader`"，`StateT Int Identity` 不是。加一个 `ReaderT`
到栈上，或者把环境改成参数传进去。

**以为换 `mtl` 之后层序无所谓。** 最隐蔽的一类。`mtlApp` 在两处都能编译，结果却
不同（表 10.2）。类型检查器只保证"能力都在"，不保证"顺序符合预期"。写 `mtl` 代码时
应当把栈写成显式的 `type`，并在测试里断言失败路径的结果——失败时状态还在不在，
是一个必须写进测试的语义选择。

## 10.6 练习

1. **改写**：把 10.3.1 节的 `countedCheck` 改成两层栈
   `ReaderT Int (MyStateT Int (Either String))`，让上限从环境读，而不是写死。
2. **实现**：为 `MyStateT` 写 `hoist`：`(forall a. m a -> n a) -> MyStateT s m a ->
   MyStateT s n a`，并说明参数为什么必须是自然变换（对**所有** `a` 一致），而不是
   只对某个类型成立的函数。
3. **证明**：设 $m$ 是单子、$T$ 是 `StateT s`。证明 $Tm$ 的两条单位律：对任意
   $x \colon Tm\,a$，$\eta \triangleright x = x$ 与 $x \triangleright \eta = x$
   （逐项代入定义 10.2）。
4. **实验**：把表 10.2 的第二个栈换成 `StateT Int (ExceptT String Identity)`，
   先用 `runStateT`、再用 `runExceptT`，写出两种 `run` 顺序的结果，并指出哪一种与
   `stackStateInside` 相同。
5. **构造**：试着写一个 `Monad` 实例，使 `StateT Int` 在失败时**保留**状态。若做
   不出来，说明卡在哪一步——为什么"保留状态"与"失败丢值"这两件事在同一个配对里
   无法同时满足。
6. **判断**：`WriterT [String]` 套在 `StateT Int` 外、以及反过来，日志与状态的交错
   顺序是否相同？用两次 `tell` 与两次 `modify` 构造一个能区分的例子。
7. **实现**：用 `ExceptT String (StateT Int Identity)` 写一个"最多执行三次"的重试：
   失败时计数加一，计数到 3 就返回 `Left`，并断言最终状态为 3。
8. **对照**：第 9 章的 `ST` 与本章的 `StateT` 都能"就地更新"，写出两者在类型上一个
   必须出现的差异（提示：`s` 是否出现在 `runST` 的结果类型里），并解释这个差异对应
   哪种保证。

## 参考文献

- **Liang, Sheng; Hudak, Paul; Jones, Mark P.** "Monad Transformers and Modular
  Interpreters." *POPL 1995*. 变换器的起源与"按能力组合解释器"的动机；10.4 节的
  思路来自此文。
- **Jones, Mark P.** "Monad Transformers Step by Step." 2006。讲义形式的实现导览；
  10.3 节手写 `StateT` 的写法参照此文。
- **Schrijvers, Tom; Piróg, Maciej; Wu, Nicolas; Jaskelioff, Mauro.** "Monad
  Transformers and Modular Algebraic Effects: What Binds Them Together."
  *Haskell Symposium 2019*. 变换器与代数效应的对应；10.4.3 节的依据。
- **`transformers`**（Hackage）：`Control.Monad.Trans.State`、`Reader`、`Except`、
  `Writer` 与 `MonadTrans` 的现行定义；10.3 节的实现与之一致。
- **`mtl`**（Hackage）：`MonadState`、`MonadReader`、`MonadError`、`MonadWriter` 与
  函数依赖；定义 10.3 据此。
