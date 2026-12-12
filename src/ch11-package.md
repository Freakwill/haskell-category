# 第 11 章 模块、包、cabal、测试与文档

> 状态：试写稿 ｜ 目标 1.2 万字 ｜ 代码：`code/src/Ch11/`、`code/haskell-book.cabal`、`code/test/Spec.hs`

前 10 章的代码都能跑，但都以"一个模块"为单位。本章把它变成一个可以交给别人的工程：先拆模块（11.2），再写成包（11.3），然后加测试（11.4）与文档（11.5）。这是一条流水线，每一步都在本书的`code/` 里真实存在，命令可以照抄。

## 11.1 问题：一个文件装不下

继续往一个文件里加代码，会遇到四件事：

1. **名字冲突。** 两个模块各有一个 `eval`，同时引入就报歧义（11.6 节第三条是实测）。
2. **无法只给一部分。** 想让别人只用求值，不想让他看见打印与内部辅助函数。
3. **无法测试。** 断言写在哪里、谁来跑、失败时如何报告，单文件脚本没有答案。
4. **无法复现。** 别人拿到文件，不知道需要哪个 GHC、哪些库、什么版本。

前两件由**模块**解决，第三件由**测试套件**解决，第四件由**包**解决。文档（11.5）是把接口写给别人看的最后一步。

## 11.2 模块：把代码拆开

### 11.2.1 模块头与导出列表

一个模块就是一个文件加一个模块头。模块名与路径一一对应：`Ch11.Expr` 必须放在`src/Ch11/Expr.hs`（`hs-source-dirs` 决定 `src` 这一层，见 11.3.1）。点号对应目录分隔符，模块名必须大写开头。

```haskell
{{#include ../code/src/Ch11/Expr.hs:expr}}
```

模块头括号里是**导出列表**：`Expr (..)` 导出类型与全部构造子，`demo` 导出那个值。列表之外的名字对外不可见。不写导出列表（`module Ch11.Expr where`）则全部导出：写起来快，代价是接口消失——任何内部辅助函数都成了公共承诺。

💬 导出列表回答的不是"哪些名字好用"，而是"哪些名字我负责维护"。列表之外的部分可以随时重写，不必担心弄坏别人的代码。

### 11.2.2 import 的三种形式

```haskell
import           Ch11.Expr (Expr (..))   -- 只引入类型与构造子
import qualified Ch11.Eval as E          -- 限定名：写 E.eval
import           Ch11.Expr hiding (demo) -- 引入除 demo 以外的全部导出
```

- 不带修饰的 `import` 把名字直接放进当前作用域，括号里可以只列需要的；
- `qualified` 要求写全限定名，`as E` 缩短它；两个模块导出同名时，这是标准的解法（11.6 节第三条）；
- `hiding` 用于排除个别名字，适合"整个模块都要，只让出一个名字"的场合。

🦂 本书的测试文件是这三种写法的实例：`Ch01.Tour` 直接引入，`Ch04.TypeClass`、`Ch10.Transformers`、`Ch11.Eval` 都用 `qualified` 加缩写——各章示例之间重名很多（`eval`、`area`、`pretty`），不限定就会撞上。

### 11.2.3 不导出构造子

导出列表还能做得更狠：`Expr` 不带 `(..)`，外部就拿不到 `Lit`、`Add`、`Neg`。实测（`code/probes/Ch11/E_export_list.hs`）：

```
Data constructor not in scope: Lit :: t0 -> a0
    Suggested fix:
      Add ‘Lit’ to the import list in the import of ‘Ch11.Expr’.
```

注意这条报错的措辞：它建议改的是 **import 列表**，而真正决定权在模块的**导出列表**——即使写成`import Ch11.Expr (Expr (..))`，模块没导出构造子，一样拿不到。

这一手与第 3 章的"封闭"方向相反、互相补充：`data` 声明在类型层封闭了"有哪几种情况"，导出列表在模块层封闭了"谁能看见这些情况"。外部只能用你给出的构造函数与观察函数，于是表示可以整个换掉（例如把 `Expr` 改成 Church 编码），客户代码一行不改。这类用法称为**抽象数据类型**（abstract data type）：类型名公开，构造子保密。

🦂 代价也直接：外部不能模式匹配，必须靠你提供的消去规则（3.4.2 节）。要不要导出构造子，等于在"让别人自己分情况"与"由我统一分情况"之间做选择。

## 11.3 包：cabal 文件

模块解决"一个文件装不下"，包解决"一堆文件没法给别人用"。一个包 = 一组模块 + 元数据 + 依赖声明，cabal 文件就是这三样的写法。

### 11.3.1 三个 stanza

本书的 `code/haskell-book.cabal` 去掉无关模块后是这样：

```cabal
library
    hs-source-dirs:   src
    exposed-modules:  Ch11.Expr
                      Ch11.Eval
                      Ch11.Pretty
    build-depends:    base >=4.16 && <5
    default-language: GHC2021
    ghc-options:      -Wall

test-suite spec
    type:             exitcode-stdio-1.0
    hs-source-dirs:   test
    main-is:          Spec.hs
    build-depends:    base
                    , haskell-book
                    , hspec >=2.10
    default-language: GHC2021
    ghc-options:      -Wall
```

- `library`：库的公共面由 `exposed-modules` 给出。模块写在文件里但没列进来，外部就看不到——11.6 节第四条的报错正是这一情形的实测。
- `hs-source-dirs`：源码根目录；`Ch11.Expr` 因此对应 `src/Ch11/Expr.hs`。
- `build-depends`：只写直接依赖。`base` 是 Prelude 所在的包，几乎每个 stanza 都要写。
- `default-language: GHC2021`：一次选定一组语言扩展，不必在文件顶部逐个写 `{-# LANGUAGE ... #-}`。
- `ghc-options: -Wall`：1.3.2 节的警告选项，对库与测试分别生效。
- `test-suite`：`type: exitcode-stdio-1.0` 表示以退出码报告结果——失败即非零退出，CI 直接读到。`main-is` 指向测试入口；它依赖 `haskell-book`，因此测试也只能看到 `exposed-modules`。

可执行程序另写一个 `executable` 段，与 `test-suite` 的差别只在 `main-is` 与没有 `type` 字段：

```cabal
executable hello
    hs-source-dirs:   src
    main-is:          Ch01/Hello.hs
    build-depends:    base
    default-language: GHC2021
```

### 11.3.2 依赖与版本界

`base >=4.16 && <5` 读作"4.16 及以上、5.0 以下"。下界来自你实际用到的 API，上界是一句诚实的声明：更高的版本我没验证过，不承诺。

Haskell 包的版本号遵循 **PVP**（Package Versioning Policy）：形如 `A.B.C.D`，前两位是主版本——`A.B` 变化意味着可能有破坏性改动，第三位及以后是兼容的增补与修复。因此上界常写成 `==4.21.*`，本书对 `base` 只写 `<5`，因为用到的都是稳定 API。

🦂 版本界不是越宽越好。写下界 `>=4.16` 而实际用了 4.21 才有的函数，别人用 4.16 构建就会失败；下界要跟着实际用法走，报错时再补。

### 11.3.3 构建、REPL 与复现

四条命令覆盖日常：

```text
cabal build          # 编译库与可执行程序
cabal test           # 跑测试套件（cabal.project 里 tests: True）
cabal repl           # 带包依赖的 GHCi，等价于 1.1 节的 ghci，但能 :m + Ch11.Eval
cabal haddock        # 生成文档（11.5 节）
```

`cabal.project` 只有两行：`packages: .`（本目录就是一个包）与 `tests: True`（构建时启用测试套件）。多包仓库在这里列多个目录。

复现靠两件事：依赖**声明**（cabal 文件）与依赖**解析**（cabal 在构建时求解版本）。解析结果可以用`index-state` 固定到某个 Hackage 索引快照；本书未固定，因此只承诺"在这台机器、GHC 9.14.1 上通过"——这也是每章报错都附实测输出的原因。`dist-newstyle/` 是构建产物，已被 `.gitignore` 排除，不要提交。

## 11.4 测试：hspec

本书的测试框架是 **hspec**，写法是"描述—断言"两层：

```haskell
describe "Ch11 模块、包与文档" $ do
    it "demo 求值为 -6" $
      E11.eval X11.demo `shouldBe` (-6)

    it "取负满足 eval (Neg e) = negate (eval e)" $
      E11.eval (X11.Neg (X11.Add (X11.Lit 2) (X11.Lit 3))) `shouldBe` (-5)

    it "打印与求值互不干扰" $
      P11.pretty X11.demo `shouldBe` "-((1 + (2 + 3)))"
```

`describe` 把相关断言归成一组，`it` 是一句可读的行为描述，`shouldBe` 比较实际值与期望值。三条断言就在 `code/test/Spec.hs` 里，`cabal test` 的真实输出：

```text
Ch11 模块、包与文档
  demo 求值为 -6 [✔]
  取负满足 eval (Neg e) = negate (eval e) [✔]
  打印与求值互不干扰 [✔]

115 examples, 0 failures
```

两点值得注意：

- **测试放在独立的 `test/` 目录**，通过 `test-suite` 依赖库。它因此是"外部使用者"：只能调用`exposed-modules` 里的东西，导出列表写漏了，测试第一个发现。
- **断言的措辞对应性质，不对应输出样例**。第二条写的是"取负满足 `eval (Neg e) = negate (eval e)`"，这是定律的一个实例；4.4.3 节说定律只能靠文档与测试，测试就写在这里。

🦂 本书把"每一行都能跑"交给这条流水线（前言的约定）：正文用 `{{#include}}` 从源码取片段，源码由`-Wall` 编译，断言由 `cabal test` 执行，`.github/workflows/code.yml` 在每次 push 时重跑一遍。文档、代码、测试三处不一致时，以测试为准改文档。

## 11.5 文档：Haddock

Haddock 从源码注释生成 HTML 文档，语法只有几条：

- `-- |` 给**下一个**定义写文档；
- `-- ^` 给**前一个**定义或字段写文档（`Expr.hs` 里构造子后的注释就是这一种）；
- `@...@` 包住代码，`>>>` 开头的是可执行示例，风格与 doctest 一致。

`Ch11/Eval.hs` 里同时出现了后两种：

```haskell
{{#include ../code/src/Ch11/Eval.hs:eval}}
```

`>>>` 那两行既是文档也是规格：读者知道 `eval` 怎么用，工具（doctest）可以核对这个例子是否真的得到`3`。

生成：

```text
cabal haddock
```

产物在 `dist-newstyle/` 下的 `doc/html/` 中，每个模块一页：导出列表在左，注释在右。**导出列表因此也是文档的目录**——11.2.1 说"列表之外的部分可以随时重写"，在这里有了第二个理由：它们根本不出现。

一条可执行的约定：导出列表里的每个名字至少写一行 `-- |`。没写文档的导出名字，等于要求别人读你的实现。

## 11.6 常见错误

**模块名与路径不符，或模块不存在。**

```
Could not find module ‘Ch11.Missing’.
    Use -v to see a list of the files searched for.
```

检查顺序：文件是否在 `hs-source-dirs` 之下、目录名是否与模块名的点号对应、模块是否写进了`exposed-modules`。

**忘了 import。**

```
Variable not in scope: eval :: Ch11.Expr.Expr -> a0
```

名字在某个模块里，但当前文件没引入。`Ch11.Expr` 被引入只带来 `Expr` 与 `demo`，`eval` 在`Ch11.Eval`，要单独 import。

**两个模块导出同名。**

```
Ambiguous occurrence ‘eval’.
    It could refer to
       either ‘Ch11.Eval.eval’,
           or ‘Ch01.Tour.eval’,
```

（完整输出见 `code/probes/Ch11/C_ambiguous.hs` 的实测。）解法：`qualified`，或 import 列表里只留需要的名字。这不是 Haskell 的麻烦，是名字管理的常态；第 4 章见过的 `describe` 与`Test.Hspec.describe` 属于同一类。

**模块写了，但没进 `exposed-modules`。** 把 `Ch11.Pretty` 从 `exposed-modules` 移到 `other-modules`，`cabal build spec` 的实测输出：

```
test/Spec.hs:25:1: error: [GHC-87110]
    Could not load module ‘Ch11.Pretty’.
    it is a hidden module in the package ‘haskell-book-0.1.0.0’
```

注意与第一条的区别：这里模块存在、路径正确、也被编译进库里，只是不对外。看到 "hidden module in the package"，去改 cabal 文件，不要改 import。

## 11.7 练习

1. 给 `Expr` 增加 `Mul Expr Expr`：说明 `Expr.hs`、`Eval.hs`、`Pretty.hs` 各要改几行，`Spec.hs` 要补哪条断言；用 `-Wall` 编译，确认警告出现在哪几个模块。
2. 把 `Ch11.Expr` 的导出列表改成 `Expr`（不带 `(..)`），同时提供 `lit :: Int -> Expr`、`add :: Expr -> Expr -> Expr`、`neg :: Expr -> Expr` 与求值、打印所需的一切。外部模块因此失去什么能力？把 `Spec.hs` 的断言改到只使用新接口。
3. 用 `qualified` 同时引入 `Ch11.Eval` 与 `Ch01.Tour` 的 `eval`，写出对 `demo` 与 `demoExpr` 各调用一次的代码，确认不再歧义。
4. 给 `Ch11.Pretty` 补上 Haddock 文档：模块注释、函数注释各一条，外加一个 `>>>` 示例。跑`cabal haddock`，检查生成页面里 `pretty` 的签名与示例是否出现。
5. 把 `demo` 从导出列表里删掉，观察 `cabal test` 的报错；解释为什么这次失败的是测试而不是库——这与 11.4 节"测试是外部使用者"有什么关系。

## 参考文献

- **Haskell 2010 Language Report**，第 5 章（Modules）。11.2 节的模块头、导出列表与 import 语法以此为准。
- **GHC 用户指南**，<https://downloads.haskell.org/ghc/latest/docs/users_guide/>。`GHC2021` 包含的扩展清单、`-Wall` 的警告集合（11.3.1 节，另见 1.3.2 节）。
- **Cabal 用户指南**，<https://cabal.readthedocs.io/>。cabal 文件各字段、`exitcode-stdio-1.0` 的含义、`index-state` 的用法（11.3 节）。
- **Package Versioning Policy**，<https://pvp.haskell.org/>。11.3.2 节版本号 `A.B.C.D` 的解读。
- **hspec 文档**，<https://hspec.github.io/>。`describe`/`it`/`shouldBe` 及命令行过滤（11.4 节）。
- **Haddock 文档**，<https://haskell-haddock.readthedocs.io/>。`-- |`、`-- ^`、`@...@` 与 `>>>`标记（11.5 节）。
