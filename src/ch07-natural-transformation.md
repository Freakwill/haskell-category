# 第 7 章 自然变换

> **状态**：试写稿（第二稿） ｜ **目标**：1.2 万字 ｜ **代码**：`code/src/Ch07/Functor.hs`

第 5 章定义了函子（定义 5.6），第 6 章给出它在 **Hask** 上的形式：类型构造子给对象映射，
`fmap` 给态射映射。本章处理下一层：函子之间的映射。程序里常见的操作是在两种容器之间转换，
例如把 `Maybe a` 变成 `[a]`。这类转换要算"一致"，只凭类型写对不够，还需要一条交换等式。
**自然变换**（natural transformation）就是这条等式的名字。

## 7.1 问题：转换必须与元素变换可交换

把 `Maybe a` 变成 `[a]`：无值变空列表，有值变单元素列表。

```haskell
{{#include ../code/src/Ch07/Functor.hs:maybe-to-list}}
```

这个函数不知道 `a` 是什么，因此不能检查、排序或构造元素，只能处置 `Nothing` 与 `Just x`
的外层结构。仅凭这一点是否足够？`Maybe Int -> [Int]` 的函数可以只保留非负整数，从类型上看
同样是"容器转换"。要排除这类函数，需要一个等式条件，而不是对实现方式的描述。

## 7.2 自然变换

**定义 7.1（自然变换）** 设 $T,S\colon\mathcal{C}\to\mathcal{D}$ 是函子。自然变换
$\alpha\colon T\Rightarrow S$ 给每个对象 $a$ 指定态射 $\alpha_a\colon Ta\to Sa$，并要求对每个
$f\colon a\to b$ 下图交换：

```
        Tf
   Ta -------> Tb
   |           |
   | α_a       | α_b
   v           v
   Sa -------> Sb
        Sf

   α_b . Tf = Sf . α_a
```

对 `maybeToList`，$T=\mathsf{Maybe}$，$S=\mathsf{List}$，自然性写成

$$
\mathsf{maybeToList}\,(\mathsf{fmap}\;f\;x)
=
\mathsf{fmap}\;f\,(\mathsf{maybeToList}\;x).
$$

左边先改元素、再把 `Maybe` 换成列表；右边先换外层、再改列表元素。自然性断言两条路的结果
相同。

**例 7.1（`maybeToList` 的自然性）** 把方块写成可执行的有限检查：

```haskell
{{#include ../code/src/Ch07/Functor.hs:naturality}}
```

测试对 `Nothing`、`Just (-1)`、`Just 3` 与 `(* 2)` 返回 `True`。一般证明按 `Maybe` 的两个
构造子分类：`Nothing` 时两边都是 `[]`；`Just x` 时两边都是 `[f x]`。

💬 定义 7.1 只要求对每个对象给出一个分量 $\alpha_a$，并对每个 $f$ 成立一条等式。分量本身是
普通态射，把这一族分量绑成整体的是交换方块——7.3 节把这一点说清楚。

### 7.2.1 非自然的同类型函数

删掉多态，得到同样形状的函数，却可以破坏自然性：

```haskell
{{#include ../code/src/Ch07/Functor.hs:non-natural}}
```

`inspectMaybe` 只保留非负整数。取 `f = (* (-1))` 与 `x = Just 1`，`inspectMaybe (fmap f x)`
得 `[]`，而 `fmap f (inspectMaybe x)` 得 `[-1]`，两边不同，所以它不是自然变换。问题不在
guard 的写法；问题在于它观察了 `Int` 的具体值，转换不再只由 `Maybe` 的结构决定。

🦂 "多态就自然"在总函数与真参数多态的范围内成立，但不是可以任意推广的口号：类型必须是
$\forall a.\,Ta\to Sa$，且函数不借 `seq`、`Typeable`、`unsafeCoerce` 窥探或制造元素。
Haskell 有 $\bot$ 与 `seq`，这条推论在严格语义下要加限定，限定的方式见 6.4 节。

## 7.3 函子范畴

函子相对范畴而言：在 **Cat** 中函子是态射（5.4 节）。固定两个范畴，换一个角度看，函子又成为
对象。

**定义 7.2（函子范畴）** 给定范畴 $\mathcal{C},\mathcal{D}$，函子范畴
$[\mathcal{C},\mathcal{D}]$ 的对象是从 $\mathcal{C}$ 到 $\mathcal{D}$ 的函子，态射是自然变换。
恒等态射的分量是 $1_{Ta}$；两个自然变换按分量复合。

三个层次并排看（表 7.1）：

| 范畴 | 对象 | 态射 |
|---|---|---|
| **Hask** | 类型 | Haskell 函数 |
| **Cat** | 小范畴 | 函子 |
| $[\mathcal{C},\mathcal{D}]$ | 函子 $\mathcal{C}\to\mathcal{D}$ | 自然变换 |

"函子是对象"与"函子是态射"不矛盾，指的不是同一个范畴。自然变换的每个分量都是普通态射，但
自然性方块把这些分量绑成一个整体；任意一组 $Ta\to Sa$ 的函数不自动构成自然变换。

### 7.3.1 `fmap` 与自然性

`fmap` 本身不是 $T\Rightarrow S$ 这种自然变换：它是函子 $T$ 的态射映射，不是两个函子之间的
转换。但 `fmap` 的类型 $(a\to b)\to fa\to fb$ 在 $a$、$b$ 上都是参数多态的；固定 $a$、令 $b$
变动，`fmap` 给出从 $\mathrm{Hom}(a,-)$ 到 $\mathrm{Hom}(Ta,T-)$ 的自然变换——这里
$\mathrm{Hom}(a,-)$ 与 $\mathrm{Hom}(Ta,T-)$ 都是从 **Hask** 到 **Set** 的函子。Wadler 的自由
定理由此得出：多态类型的实现被迫对每个类型"做同样的事"。Yoneda 引理给出这一步的完整形式：
从 $\mathrm{Hom}(a,-)$ 到 $\mathrm{Hom}(Ta,T-)$ 的自然变换由 $Ta$ 上的一个自同态确定，`fmap`
对应的即是取 $f = 1_a$ 的那个自同态。

这一观察给出检查 API 的办法。若一个库声称某函数是"泛型容器转换"，只给出几个类型上的实现
不够；还应核对转换与 `fmap` 是否可交换。不可交换通常意味着它在观察、丢弃或人为生成元素，
调用者就不能自由移动 `map` 的位置。

## 7.4 常见错误

**把"自然"读成日常用语。** 自然性是交换方块的技术条件，不表示实现简单、效率高或符合直觉。
`maybeToList` 自然，因为它与任意 `f` 可交换；`inspectMaybe` 不自然，因为存在具体的 `f` 使
方块不等。

**以为多态函数自动自然。** 在纯粹、总的参数多态语言里，参数多态可以推出自然性（自由定理）。
Haskell 有 `seq`、异常与 $\bot$，所以这句话只在忽略 $\bot$ 后成立；需要严格语义时回到 6.4
节的出路。

## 7.5 练习

1. 定义 `eitherToList :: Either e a -> [a]`，证明它是从 `Either e` 到列表的自然变换。
2. 给出一个 `Maybe Int -> [Int]` 函数，它不是自然变换；用具体的 `f` 与 `x` 写出自然性方块
   两边不同的结果。
3. 设 $\alpha\colon T\Rightarrow S$、$\beta\colon S\Rightarrow U$ 是自然变换，证明按分量复合的
   $\beta\circ\alpha$ 仍满足自然性。
4. 说明为什么 $\mathrm{Hom}(a,-)$ 与 $\mathrm{Hom}(Ta,T-)$ 都是从 **Hask** 到 **Set** 的函子，
   并写出它们在对象与态射上的作用。

## 参考文献

- **Awodey, Steve.** *Category Theory*, 2nd ed. Oxford University Press, 2006. §1.4（函子）、
  §7.4（自然性）、§7.7（函子范畴）。定义 7.1、7.2 与自然性方块的表述据此。
- **Wadler, Philip.** "Theorems for Free!" *FPCA 1989*. 参数多态、自然性与自由定理的关系；
  7.2.1 与 7.3.1 的限定以第 6 章关于 $\bot$ 的结论为界。
- **Danielsson, Nils Anders; Hughes, John; Jansson, Patrik; Gibbons, Jeremy.** "Fast and
  Loose Reasoning is Morally Correct." *POPL 2006*. 在含 $\bot$ 的 Haskell 中使用全函数等式
  推理的条件。
