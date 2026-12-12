-- | 第 11 章的最小例子：表达式类型。用来说明模块、包、测试与文档。
module Ch11.Expr
    ( Expr (..)   -- ^ 导出类型与全部构造子
    , demo        -- ^ 贯穿本章的例子
    ) where

-- ANCHOR: expr
-- | 算术表达式。构造子只有三种，模式匹配因此可以穷尽。
--
-- @
-- data Expr = Lit Int | Add Expr Expr | Neg Expr
-- @
data Expr
    = Lit Int            -- ^ 整数字面量
    | Add Expr Expr      -- ^ 加法，两个子表达式
    | Neg Expr           -- ^ 取负
    deriving (Eq, Show)

-- | 例子：@1 + (2 + 3)@ 取负，求值得 @-6@。
demo :: Expr
demo = Neg (Add (Lit 1) (Add (Lit 2) (Lit 3)))
-- ANCHOR_END: expr
