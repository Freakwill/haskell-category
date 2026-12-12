-- | 求值：只依赖表达式类型，不依赖打印。
module Ch11.Eval
    ( eval
    ) where

import           Ch11.Expr (Expr (..))

-- ANCHOR: eval
-- | 把表达式算成整数。
--
-- >>> eval (Add (Lit 1) (Lit 2))
-- 3
eval :: Expr -> Int
eval (Lit n)   = n
eval (Add a b) = eval a + eval b
eval (Neg a)   = negate (eval a)
-- ANCHOR_END: eval
