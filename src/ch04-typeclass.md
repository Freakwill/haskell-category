# 第 4 章 类型类：ad-hoc 多态

- [4.1 问题：多态](#41-%E9%97%AE%E9%A2%98%E5%A4%9A%E6%80%81)
  - [4.1.1 Python 实现](#411-python-%E5%AE%9E%E7%8E%B0)
  - [4.1.2 Haskell 实现](#412-haskell-%E5%AE%9E%E7%8E%B0)
- [4.2 类的语法](#42-%E7%B1%BB%E7%9A%84%E8%AF%AD%E6%B3%95)
- [4.3 其他语言的抽象机制](#43-%E5%85%B6%E4%BB%96%E8%AF%AD%E8%A8%80%E7%9A%84%E6%8A%BD%E8%B1%A1%E6%9C%BA%E5%88%B6)
  - [4.3.1 接口](#431-%E6%8E%A5%E5%8F%A3)
  - [4.3.2 元类](#432-%E5%85%83%E7%B1%BB)
  - [4.3.3 泛型与 concepts](#433-%E6%B3%9B%E5%9E%8B%E4%B8%8E-concepts)
  - [4.3.4 与类型类的差别](#434-%E4%B8%8E%E7%B1%BB%E5%9E%8B%E7%B1%BB%E7%9A%84%E5%B7%AE%E5%88%AB)
- [4.4 HoTT 视角：约束是类型上的结构](#44-hott-%E8%A7%86%E8%A7%92%E7%BA%A6%E6%9D%9F%E6%98%AF%E7%B1%BB%E5%9E%8B%E4%B8%8A%E7%9A%84%E7%BB%93%E6%9E%84)
  - [4.4.1 约束是类型](#441-%E7%BA%A6%E6%9D%9F%E6%98%AF%E7%B1%BB%E5%9E%8B)
  - [4.4.2 记录与 Σ 型：定律不在其中](#442-%E8%AE%B0%E5%BD%95%E4%B8%8E-%CF%83-%E5%9E%8B%E5%AE%9A%E5%BE%8B%E4%B8%8D%E5%9C%A8%E5%85%B6%E4%B8%AD)
  - [4.4.3 定律是义务](#443-%E5%AE%9A%E5%BE%8B%E6%98%AF%E4%B9%89%E5%8A%A1)
  - [4.4.4 实例的 coherence](#444-%E5%AE%9E%E4%BE%8B%E7%9A%84-coherence)
  - [4.4.5 为什么定律检查不了](#445-%E4%B8%BA%E4%BB%80%E4%B9%88%E5%AE%9A%E5%BE%8B%E6%A3%80%E6%9F%A5%E4%B8%8D%E4%BA%86)
- [4.5 Haskell 近亲语言的类型系统](#45-haskell-%E8%BF%91%E4%BA%B2%E8%AF%AD%E8%A8%80%E7%9A%84%E7%B1%BB%E5%9E%8B%E7%B3%BB%E7%BB%9F)
  - [4.5.1 依值类型](#451-%E4%BE%9D%E5%80%BC%E7%B1%BB%E5%9E%8B)
  - [4.5.2 细化类型](#452-%E7%BB%86%E5%8C%96%E7%B1%BB%E5%9E%8B)
  - [4.5.3 资源、效果与渐进](#453-%E8%B5%84%E6%BA%90%E6%95%88%E6%9E%9C%E4%B8%8E%E6%B8%90%E8%BF%9B)
  - [4.5.4 各自放弃了什么](#454-%E5%90%84%E8%87%AA%E6%94%BE%E5%BC%83%E4%BA%86%E4%BB%80%E4%B9%88)
- [4.6 常见错误](#46-%E5%B8%B8%E8%A7%81%E9%94%99%E8%AF%AF)
- [4.7 练习](#47-%E7%BB%83%E4%B9%A0)
- [参考文献](#%E5%8F%82%E8%80%83%E6%96%87%E7%8C%AE)



> 状态：试写稿 ｜ 目标 1.4 万字 ｜ 代码：`code/src/Ch04/TypeClass.hs`

第 2 章的 `id :: a -> a` 对每个类型做同一件事。本章处理另一种情形：同一个名字，对不同类型做不同的事。这类多态在 Haskell 里由**类型类**（type class）承担。本章说明它的语法、它与面向对象多态的差别（4.3 节），以及它的约束在类型论中是什么。

## 4.1 问题：多态

先区分两种多态。

```haskell
id :: a -> a
id x = x
```

`id` 只有一份实现，参数类型由调用点决定。这称为**参数多态**（parametric polymorphism）：一个定义，适用于所有类型，行为与类型无关。

```haskell
(==) :: Eq a => a -> a -> Bool
```

`(==)` 的行为依类型而变：整数比较数值，字符串逐字符比较，自定义类型按声明决定。这称为**ad-hoc 多态**（ad-hoc polymorphism，也称 overloading）：同一个名字配多份实现，由类型选择。参数多态无法表达这件事——`id` 只有一种行为可写。

### 4.1.1 Python 实现

Python 用三种方式处理"按类型选实现"。

**第一种：鸭子类型。** 只要有 `describe` 方法就能调用，签名里不写任何约束。

```python
{{#include ../code/python/describe_dispatch.py:duck}}
```

运行 `describe_duck(WithoutDescribe())` 得到：

```
AttributeError: 'WithoutDescribe' object has no attribute 'describe'
```

错误在调用时发生，而且发生在被调函数内部，堆栈指向 `x.describe()` 这一行，不指向调用点。调用者无法从签名判断需要什么。

**第二种：`Protocol`。** 用类型标注描述结构要求，供静态检查器使用。

```python
{{#include ../code/python/describe_dispatch.py:protocol}}
```

`def f(x: Describable) -> str` 现在能说明 x 需要什么。但协议只作用于类型检查，运行时没有任何变化：传一个不带 `describe` 的对象仍然能通过，直到调用时才失败。

**第三种：`singledispatch`。** 这是 ad-hoc 多态的直接对应物：按第一个参数的类型查表，选择实现。

```python
{{#include ../code/python/describe_dispatch.py:dispatch}}
```

运行：

```
$ python3 code/python/describe_dispatch.py
true
[true, false]
TypeError: no description for int
```

三行分别对应 `describe(True)`、`describe([True, False])`、`describe(3)`。列表的实现递归调用 `describe`，因此元素类型也必须注册过，否则落到默认分支。这三点与 Haskell 的对应关系见表 4.1：

| | 何时决定实现 | 遗漏一项时 | 能否对类型构造器抽象 |
|---|---|---|---|
| 鸭子类型 | 调用时（属性查找） | 调用时 `AttributeError` | 不能 |
| `Protocol` | 静态检查时 | 检查器报错，运行时不报 | 不能 |
| `singledispatch` | 调用时（查注册表） | 调用时落到默认分支 | 不能 |

第三列决定了 `class Container f` 能否写成。`Container f` 要对"任意的容器类型构造器"写一份实现，而 Python 的类型系统里没有高阶类型（higher-kinded type）。三点值得分清。第一，`TypeVar` 的取值范围是**饱和类型**（proper type，kind 为 `*`）：`int`、`str`、`list[int]` 都可以作它的取值，类型构造器 `list` 本身不行——Python 的类型层没有给构造器一个一等表示。第二，裸的 `list` 作类型注解时被解释为 `list[Any]`，不是"列表构造器"；`list[int]` 这样的参数化写法在运行时是 `types.GenericAlias` 对象，也不是 class。第三，运行时可以把 `list` 当值传递（它是 `type` 的实例），但那是值层的对象，不等于类型层的高阶类型。Haskell 的类型变量可以取 `[]`、`Maybe` 这类构造器（kind 不同，见 6.1.1 节），这才使 `class Container f` 成为可能。这不是语法缺失，是类型系统的表达力边界。

### 4.1.2 Haskell 实现

Haskell 把"某类型支持哪些操作"写成一个类：

```haskell
{{#include ../code/src/Ch04/TypeClass.hs:describe-class}}
```

`class` 声明两个方法：`describe` 必须有实现，`describeAll` 给了默认实现（`map describe`），实例可以覆盖它，也可以不管。

实例用 `instance` 声明，可以依赖别的约束：

```haskell
{{#include ../code/src/Ch04/TypeClass.hs:describe-maybe}}
```

这段 `instance` 声明的意思是：只要元素类型可描述，`Maybe` 与列表就可描述。这不是继承，而是**约束的传播**：使用 `describe (Just True)` 时，编译器需要 `Describable Bool`，而它来自更早的那个实例。

约束写在类型签名里，是类型的一部分：

```haskell
describeAll :: Describable a => [a] -> [String]
```

读法是：对任意类型 `a`，若 `a` 是 `Describable` 的实例，则本函数可用。调用点必须能提供这个证据，否则编译失败。这与 Python 三种写法都不同：判断发生在编译期，且证据沿调用链传递。

## 4.2 类的语法

**超类约束。** 类可以要求实例先满足另一个类：

```haskell
class Eq a => Ord a where
    compare :: a -> a -> Ordering
```

`Ord` 的每个实例必须先是 `Eq` 的实例。这条要求写在类头上，因此任何使用 `Ord` 的地方都自动获得 `Eq` 的能力。

**对类型构造器抽象。** 类的参数不限于具体类型，也可以是类型构造器：

```haskell
{{#include ../code/src/Ch04/TypeClass.hs:container}}
```

`f` 在 `class Container f` 中代表一个类型构造器，`empty :: f a` 对任意 `a` 成立。`[]` 的实例把 `f` 取为列表构造器。这是 Python 三种写法都无法表达的部分。

**实例与类型的对应关系。** 一个类可以有多个互不相干的实例，实例之间没有子类型关系：

```haskell
{{#include ../code/src/Ch04/TypeClass.hs:area-class}}
```

`Shape` 与 `Side` 之间没有任何关系，二者都只是 `Area` 的实例。把它们放进同一个列表则需要一个共同的类型：

```
Couldn't match expected type 'Shape' with actual type 'Side'
```

🦂 这是本节最容易被忽略的一点：**类型类不引入子类型**。`Area a => [a]` 里的所有元素必须是同一个具体类型。若确实需要混装，要另加一层包装（存在类型或 `Either`）。

**`deriving`用法。** 编译器可以为若干标准类生成实例：

```haskell
data Shape = Circle Double | Rect Double Double
    deriving (Eq, Show)
```

派生的是结构性的实现：`Eq` 逐字段比较，`Show` 按构造子名与字段顺序打印。

**例 4.1（`deriving Ord` 的比较顺序）** 对记录类型，`Ord` 先比第一个字段，相等时再比第二个：

```haskell
{{#include ../code/src/Ch04/TypeClass.hs:person-ord}}
```

测试中核对两条比较：

```haskell
compare (Person 30 "Alice") (Person 25 "Bob")  -- GT
compare (Person 25 "Zed")   (Person 25 "Amy")  -- GT
```

🦂 第一条由 `age` 决定；第二条在 `age` 相等时由 `name` 决定。若业务上要求"先比姓名"，`deriving` 给出的顺序就是错的，必须手写实例。派生给出的是可用的默认值，不是正确的语义。字段顺序一旦调整，比较结果随之改变，且不触发任何警告。

## 4.3 其他语言的抽象机制

类型类同时做三件事：声明一组操作、按类型选择实现、在编译期检查。别的语言把这三件事分给不同的机制。本节依次看接口（4.3.1）、元类（4.3.2）、泛型约束（4.3.3），最后把它们与类型类放在一张表里比较（4.3.4）。

### 4.3.1 接口

**接口**（interface）是面向对象语言里的一类声明：只列出一组方法签名，不给实现，由各个类分别实现。Java 用 `interface` 声明、用 `implements` 显式实现：

```text
interface Describable {
    String describe();
}

class Bool implements Describable {
    private final boolean v;
    Bool(boolean v) { this.v = v; }
    public String describe() { return v ? "true" : "false"; }
}
```

Go 不写 `implements`：方法集合一致，接口即被满足，实现关系由编译器检查。

```text
type Describable interface {
    Describe() string
}

type Bool struct{ v bool }

func (b Bool) Describe() string {
    if b.v {
        return "true"
    }
    return "false"
}
```

两种语言的满足关系不同：Java 是**名义的**（nominal），必须在类声明处写出 `implements`；Go 是 **结构的**（structural），只看方法集合，不看声明。C++ 没有 `interface` 关键字，用纯虚函数组成的抽象类近似，满足关系同样是名义的。三者的共同点是：接口由方法集合描述"支持哪些操作"，调用时按对象的实际类型选择实现。

### 4.3.2 元类

Python 的类型层没有接口式的声明：4.1.1 节的 `Protocol` 只影响静态检查，运行时不作任何校验。能真正介入类型的是**元类**（metaclass）。

在 Python 里类本身是对象，由元类创建，默认的元类是 `type`。自定义元类在 `class` 语句执行时介入，可以检查、改写甚至拒绝类的定义：

```python
class RequiresCombine(type):
    def __new__(mcls, name, bases, ns):
        cls = super().__new__(mcls, name, bases, ns)
        if not hasattr(cls, "combine"):
            raise TypeError(f"{name} 没有定义 combine")
        return cls
```

把它写进 `metaclass=`，缺少 `combine` 的类在**定义时**就失败，不必等到调用（`code/python/metaclass_check.py`，本机实测）：

```text
$ python3 code/python/metaclass_check.py
Money 创建成功: Money(3)
Rate 被拒绝: Rate 没有定义 combine
```

`abc` 模块里的 `ABC` 也是同一层的东西：`ABCMeta` 就是一个元类，`register` 是向它登记。元类能做的事不止检查——它可以往类里注入方法、改写属性、把新类登记到注册表。类型类做不到这些，它只声明约束，不产生代码。

### 4.3.3 泛型与 concepts

C++ 用模板加 **concepts**（C++20）：约束写成编译期的谓词，只要类型具备满足签名的操作就通过，不需要在任何地方声明实例。

```cpp
#include <concepts>

template <class T>
concept Combinable = requires(T a, T b) { { a.combine(b) } -> std::same_as<T>; };

template <Combinable T>
T twice(T x) { return x.combine(x); }
```

检查发生在模板实例化时，错误指向调用点；每个具体类型各生成一份代码（单态化），运行时没有字典，也没有虚表。

Go 1.18 起有类型参数，约束是接口——类型集合加方法集合：

```go
type Number interface{ ~int | ~float64 }

func Sum[T Number](xs []T) T {
    var s T
    for _, x := range xs {
        s += x
    }
    return s
}
```

`~int` 表示"底层类型是 `int` 的所有类型"。`+` 之所以可用，是因为类型集合里每个类型都支持它。Go 没有高阶类型，`Container f` 这样的约束写不出来。

Nim 的 concepts 与 C++ 同类，写法更接近"要求一段代码能通过类型检查"（Nim 把 concepts 列在实验特性手册里，语法可能变动）：

```nim
type Combinable = concept x, y
  x.combine(y) is typeof(x)

proc twice[T: Combinable](x: T): T = x.combine(x)
```

三种机制的共同点：约束是**结构性的**，由类型自身具备的操作决定，实例不必显式声明；检查点在**使用处**（实例化），而不在某个声明处。类型类恰好在两点上都相反——名义式的实例、声明处的检查。

### 4.3.4 与类型类的差别

逐项对照见表 4.2。

| | 类型类 | 接口 | 元类 | 泛型概念 |
|---|---|---|---|---|
| 关系如何建立 | 显式 `instance`，名义 | Java 名义 / Go 结构 | 类声明处的 `metaclass=` | 结构，由成员决定 |
| 检查时机 | 实例声明处；使用点解析约束 | 调用点，动态分派 | 类创建时，`class` 语句执行 | 模板实例化时 |
| 实现如何分派 | 字典传递，运行时可查 | 虚表，按对象的实际类型 | 查 MRO | 单态化，无运行时字典 |
| 为已有类型新增实现 | 能，写一个新实例 | Java 不能，Go 无需新增 | 不能，须改类或子类 | 不能，须给类型加成员 |
| 对类型构造器抽象 | 能（`Container f`） | 不能 | 不能 | C++ 能，Go 与 Nim 不能 |
| 定律由谁保证 | 文档与测试 | 文档与测试 | 文档与测试 | 文档与测试 |

前两行是这张表的要害。类型类把关系写在**类型之外**（实例声明），在使用点解析；接口把关系写在**类型声明处**（`implements`）或干脆不写（Go）；元类把检查放在**类型被创建的那一刻**；泛型概念不写任何关系，使用点按成员的形状即时判断。这四种位置决定了后面三行：分派手段、能否为已有类型补加、能否对构造器抽象。

第三行影响性能与可预测性：`show x` 的目标实现由 `x` 的静态类型确定，运行时查字典；接口要走虚表，按对象的实际类型找；C++、Go、Nim 在编译期把每处实例化展开成专用代码，运行时不查任何表，代价是代码体积。

第四行是开放与封闭的分界。Haskell 可以为别人的类型写实例（orphan instance 说明这被视为一种负担而非禁忌），接口做不到——除非改那个类；结构性的机制则不需要"补"，类型原本有什么操作就满足什么约束。

◇ **类型类的作用是约束，不是继承。** 接口建立"是一种"的关系，类型类只声明"支持哪些操作"。`Circle` 不是 `Area` 的子类型，它只是 `Area` 的一个实例。这一条对四种机制都成立：约束描述的是"能用什么操作"，不是"属于哪一类"。

一句话概括四种机制的分工：接口管**对象能做什么**，元类管**类的形状**，泛型概念管**实例化时的形状**，类型类管**类型的用途**。Python 里与类型类最接近的不是元类，而是 4.1.1 节的`singledispatch`——它按类型分派，且可以在任何位置登记新实现，代价是运行时查表、且不进签名。

## 4.4 HoTT 视角：约束是类型上的结构

第 3 章把类型读作空间。在这一读法下，类型类约束是什么？本节先给出约束的类型论读法（4.4.1），再说明一个类提供了什么、缺了什么（4.4.2、4.4.3），最后交代两处技术限制：实例的 coherence（4.4.4）与定律的不可检查（4.4.5）。

### 4.4.1 约束是类型

**定义 4.1（类型类约束）** 一个类型类 $C$ 的约束是对类型的谓词：对每个类型 $a$，$C\,a$ 这个类型要么有元素（存在实例），要么为空（不存在实例）。约束作为类型的一部分出现在签名中，由编译器在调用点解析。

注意 kind：`Describable a` 的 kind 是 `Constraint`，**不是** `Type`——它不能出现在值的位置，也没有普通的类型构造子地位。因此"约束是类型"要按**语义**读，不按 GHC 的类型分类读：在 System FC 的字典翻译里，一个约束对应一个字典类型，实例声明就是构造这个字典，调用点把它作为参数传入。这与第 3 章的"命题即类型"方向一致，但这里的命题关于类型，而不是关于值。

### 4.4.2 记录与 Σ 型：定律不在其中

一个实例提供若干运算与常量。把这些方法收集起来，得到一个记录类型：

$$
\mathrm{Dict}_{\mathrm{Combine}}(a) \;=\; (a \to a \to a)
$$

数学上要的对象比它多一个分量——一个函数，连同它满足结合律的证明：

$$
\sum_{f \,:\, a \to a \to a} \mathrm{Assoc}(f)
$$

Haskell 的类只给出第一个分量，证明不在其中：

```haskell
class Combine a where
    combine :: a -> a -> a
```

### 4.4.3 定律是义务

结合律没有出现在类型里，它写在文档和测试里。Haskell 的类提供的是**结构**（structure）；**定律**（law）是实例作者必须遵守的义务，不是数据。定律在软件工程里相近的词是**契约**（contract）。称之为义务是为了强调一件事：编译器不检查定律，任何数据里也存不下定律，成立的唯一保证是写实例的人遵守。

💬 **公理、定律、定理。** **公理**是定义某类结构时必须成立的条件，不成立就谈不上是该结构；**定律**是结构给定之后，实例应当满足而语言并不检查的条件；**定理**是从前两者推出的命题。同一批等式可以随语境落在不同的位置：结合律在范畴论里是公理（定义 5.1 的一部分），而`Functor` 实例的保恒等与保复合在 Haskell 里是定律（编译器不查）。判据不在写法，而在**谁负责保证**：定义负责的是公理，文档与测试负责的是定律。

**例 4.2（减法不满足结合律）** 把上面的分析落到一个具体反例上。类只声明签名，定律写在注释里：

```haskell
{{#include ../code/src/Ch04/TypeClass.hs:combine-class}}
```

🦂 `String` 的实例满足结合律，`Diff` 的实例不满足。类型系统对二者一视同仁：都能编译，都能通过类型检查。唯一能发现差别的方式是在具体值上抽查：

```haskell
{{#include ../code/src/Ch04/TypeClass.hs:assoc-check}}
```

测试中的真实结果：

```haskell
associatesOn ["a", "b", "c"]          -- True
associatesOn [Diff 1, Diff 2, Diff 3] -- False
combine (combine (Diff 1) (Diff 2)) (Diff 3)  -- Diff (-4)
combine (Diff 1) (combine (Diff 2) (Diff 3))  -- Diff 2
```

`1 - (2 - 3) = 2`，而 `(1 - 2) - 3 = -4`。减法不满足结合律，这是初等算术中的事实；但写成实例之后，编译器不会再提醒一次。

抽查只能证伪，不能证明。`associatesOn` 在三个元素上通过，不代表在四个元素上通过，更不代表对任意元素成立。定律的证明只能靠人：写在文档里、在 code review 中核对、在需要时用等式推理完成。后文出现的定律亦如此。

这一区分也解释了为什么库的文档必须写定律。类型签名说明"能做什么"，定律说明"做了之后能用什么等式推理"。前者编译器检查，后者只有文档与测试。

### 4.4.4 实例的 coherence

**定义 4.2（实例的 coherence）**：若对任意类型 $a$ 与类 $C$，程序的任何位置至多有一个可用实例，则称该类是 **coherent** 的。此时"$a$ 是 $C$ 的实例"是一个**性质**（property），而不是一份可以挑选的数据。

🦂 **用第 3 章的语言说：coherence 就是实例空间是命题。** 字典类型 $\mathrm{Dict}_C(a)$ 若是 -1-截断的（任意两个元素都相等），"有实例"与"有哪个实例"就没有区别；反之，若同一类型能有两个不相等的字典，$C\,a$ 就只是结构而不是性质。Haskell 原则上按前者工作：实例全局唯一，编译器按类型查表。但这条保证可以被破坏——重叠实例（overlapping instances）与孤儿实例（orphan instances）都能让同一类型在不同模块看到不同实现，此时 coherence 失效，"选哪个实例"开始影响结果。

### 4.4.5 为什么定律检查不了

定律的陈述用到等号：`combine (combine x y) z == combine x (combine y z)`。在 Haskell 里，这个等号属于 `Eq` 类，是一个返回 `Bool` 的判定过程；在第 3 章的意义上，它不是恒等类型。类型系统能检查的是"有没有 `combine`"，不能检查"`combine` 是否结合"。这不是实现上的疏忽，但要讲准确：GHC 并非没有相等类型——`Data.Type.Equality` 的 `(:~:)` 与约束 `(~)` 表达**类型之间的名义相等**，由编译器按类型等式解出。缺的是 HoTT 意义的恒等类型：**值之间的等式**（例如结合律）不是一个可以交给类型检查器的命题，编译器也不会生成它的证明。类型类定律正好落在这一层，所以检查不了。

## 4.5 Haskell 近亲语言的类型系统

本章主要以 Python 为对照。类型系统的设计空间远不止"有无静态检查"，这一节列出与 Haskell 关系最近的几支，说明它们各自放松或收紧了哪一条。

### 4.5.1 依值类型

Haskell 的类型不依赖值。`replicate :: Int -> a -> [a]` 的长度只存在于运行时，类型里写不出来。**依值类型**（dependent type）把值放进类型：

```agda
replicate : ∀ {A : Set} → (n : Nat) → A → Vec A n
```

返回值的长度与参数 `n` 相同，这一点由类型检查器保证。Haskell 要达到同样效果，只能用类型级自然数加单例类型模拟，写法和错误信息都会变长。

四个系统的差别在基础与取向（表 4.3）：

| 系统 | 基础 | 等式与证明 | 终止性检查 | 主要用途 |
|---|---|---|---|---|
| Agda | Martin-Löf 类型论 | `x ≡ y` 是类型，项是证明 | 有 | 研究与形式化 |
| Idris 2 | 依值类型 + 定量类型 | 同上 | 有，`%default total` | 通用编程 |
| Lean 4 | 依值类型 + 归纳类型 | `Prop` 中证明无关 | 有 | 数学形式化 |
| Coq / Rocq | 归纳构造演算 | `Prop` 与 `Type` 分层 | 有 | 形式化验证 |

🦂 依值类型不是"更强的 Haskell"。三处差别要先知道，而且因果要说准：**定义相等**的判定依赖规范化，所以系统要求终止性检查（或把部分检查推迟到运行期）；**证明搜索**——这个类型有没有元素——不可判定，因此类型错误常常表现为"证明目标对不上"，而不是"类型不匹配"；证明与程序共用一套语法，写起来比 Haskell 冗长。

### 4.5.2 细化类型

**细化类型**（refinement type）在既有类型上加一个谓词，检查交给 SMT 求解器。本书指的代表是 **Liquid Haskell**——它不是另一门语言，而是 Haskell 的**注释式扩展**：细化写进 `{-@ ... @-}` 注释，由 Liquid Haskell 在编译期求解。一个完整例子：

```haskell
{-@ safeHead :: {xs : [a] | len xs > 0} -> a @-}
safeHead :: [a] -> a
safeHead (x : _) = x
```

`safeHead` 的 Haskell 类型仍是 `[a] -> a`，但注释要求调用点给出"长度大于零"的证据：`safeHead []` 被拒绝，`head` 的普通类型管不住这件事。求解是双向的：能归入可判定片段的约束自动通过，归不进去的拒绝，或要求更细的注释。（示例依 Liquid Haskell 官方教程；本机未安装，未实测。）

🦂 细化类型改的是**证据来源**，不是"类型更强"这句空话：类约束的证据是实例（4.4.1 节），细化类型的证据由求解器搜索。同一思路还见于 F* 与 Dafny（同样用 SMT）；TypeScript 的 narrowing 只是控制流收窄，与细化类型不是同一物。

### 4.5.3 资源、效果与渐进

**线性类型。** Linear Haskell 用 `a %1 -> b` 表示参数恰好使用一次。它约束资源的用量，与单子约束副作用的顺序是两条不同的轴。

**效果系统。** Koka、Eff 把能做什么写成效果行，例如 `() -> <io,exn> a`。Haskell 用一个 `IO`概括全部副作用，效果系统逐项列出。

**渐进类型。** TypeScript 与 Python 的 `typing` 允许部分标注：有标注的检查，没标注的放过。这是 4.1.1 节三种写法的系统化版本，取舍与 `Protocol` 相同——用检查范围换迁移成本。

### 4.5.4 各自放弃了什么

四条轴：类型能否依赖值、等式是否为类型、终止性是否检查、副作用是否写进类型。

- Haskell：不依值，等式不是类型，不检查终止，副作用写进 `IO`；
- Agda、Idris、Lean、Coq：依值，等式是类型，检查终止，副作用靠单子或 `IO`；
- Liquid Haskell：不依值，签名可带谓词，检查交给 SMT；
- Linear Haskell：不依值，用使用次数约束资源。

没有一种组合全面占优。依值与终止性检查带来表达力，代价是检查更慢、写法更长；Haskell 的选择是让类型检查在本书用到的片段内保持可判定、错误信息保持短，把等式与定律留给文档（4.4.3 节）。可判定性不是 GHC 的全局性质：类型族、开放递归的实例搜索都可能让它失效，`UndecidableInstances` 这个扩展名就是证据。

## 4.6 常见错误

**遗漏约束。** 在签名中忘记写约束，或约束不足以确定类型时，编译器的报错形式不同。前者的典型信息是：

```
No instance for (Show a) arising from a use of 'show'
```

后者的典型信息是歧义类型变量——这正是本书测试中真实遇到的一次：

```
Ambiguous type variable 'a0' arising from a use of 'show'
  prevents the constraint '(Show a0)' from being solved.
  Probable fix: use a type annotation to specify what 'a0' should be.
```

原因是 `eitherRec show (\x -> show (x * 2)) (Right 7)` 中，`Right 7` 使左侧类型完全不受约束，而 `show` 又要求它有 `Show` 实例。加一处类型标注即可解决。

**与同名的库函数冲突。** 类方法常与常见函数重名：

```
Ambiguous occurrence 'describe'.
It could refer to
   either 'Ch04.TypeClass.describe',
   or 'Test.Hspec.describe'
```

这不是类型类的缺陷，而是导入方式的问题：用 `import qualified` 或 `hiding`。重名的另一个常见来源是不同章节的示例模块导出同名函数（本书的 `area` 在 Ch03 与 Ch04 中都出现）。

**把不同类型的实例放进同一个列表。**

```
Couldn't match expected type 'Shape' with actual type 'Side'
```

类型类的实例不构成子类型，`[Circle 1, Side 1]` 不合法。若确实要混装，用 `Either Shape Side`或存在类型包装。

**以为 `deriving` 派生的是语义。** `deriving Ord` 按字段声明顺序比较，`deriving Eq` 逐字段比较。二者都是结构性的，与业务语义无关。字段顺序变化会静默改变比较结果，且不触发任何警告。

## 4.7 练习

1. 为 `Bool`、`Maybe a`、`[a]` 之外的第三种类型写 `Describable` 实例，要求使用默认的`describeAll`，并说明默认实现为什么够用。
2. 把 `Area` 的实例改为记录字段形式（`data Shape = Shape { area :: Double }`），比较两种写法在"增加一种形状"时的改动量。
3. 证明 `String` 上的 `(++)` 满足结合律：对任意字符串 `x, y, z`，`(x ++ y) ++ z = x ++ (y ++ z)`（对 `x` 归纳）。
4. 证明：若 `f` 满足结合律，则由 `combine x y = f x y` 定义的实例满足 `Combine` 的定律。
5. 为 `Diff` 增加一个满足结合律的变体（例如在 `Diff` 上定义加法），使 `associatesOn` 返回`True`，并用三个具体值说明。
6. 构造一个类型，使它同时是 `Combine` 与 `Describable` 的实例，且两个类的定律都成立。

## 参考文献

- **Haskell 2010 Language Report.** 第 4 章（声明与绑定）中类型类与实例的语法，本章 4.2 节的规则以此为准；`deriving` 的派生规则见同一章。
- **The Univalent Foundations Program.** *Homotopy Type Theory: Univalent Foundations of Mathematics*. IAS, 2013. 第 2 章（类型族与恒等类型）、第 3 章（集合与纯命题）。4.4 节的"约束是类型族""实例空间是命题"两个说法取自这两章的约定。
- **`base` 文档**：`Data.Eq`、`Data.Ord`、`Data.Semigroup`、`Data.Monoid` 的类声明与文档中的定律列表；`Control.Monad` 的单子定律留待第 9 章。
- **`functools.singledispatch`**（Python 标准库）：4.1.1 节"按类型查表"的实现依据。
- **Agda**：*Agda User's Manual*（`Vec`、`Set` 与终止性检查）；Bove, Ana; Dybjer, Peter."Dependent Types at Work." 2009。4.5.1 节的 `Vec` 例子取自此文。
- **Brady, Edwin.** "Idris 2: Quantitative Type Theory in Practice." *ECOOP 2021*.4.5.1 节的定量类型与 `%default total`。
- **Carneiro, Mario.** "The Type Theory of Lean." 2019，<https://github.com/digama0/lean-type-theory>。Lean 4 的 `Prop` 与证明无关取自这份讲稿。
- **Coq / Rocq**：*Reference Manual*，归纳构造演算与 `Prop`/`Type` 的分层。
- **Rondon, Patrick M.; Kawaguchi, Ming; Jhala, Ranjit.** "Liquid Types." *PLDI 2008*；`liquidhaskell` 文档。4.5.2 节的细化类型签名。
- **Bernardy, Jean-Philippe; Boespflug, Mathieu; Newton, Ryan R.; Peyton Jones, Simon;Spiwack, Arnaud.** "Linear Haskell: Practical Linearity in a Higher-Order Polymorphic Language." *POPL 2018*。4.5.3 节的 `%1 ->`。
- **Leijen, Daan.** "Koka: Programming with Row Polymorphic Effect Types." 2014.4.5.3 节的效果行。
