-- | 打印：同一棵树的另一种解释，与求值互不干扰。
module Ch11.Pretty
    ( pretty
    ) where

import           Ch11.Expr (Expr (..))

-- ANCHOR: pretty
-- | 中缀形式打印。保留全部括号，因此不依赖优先级规则。
--
-- >>> pretty (Neg (Lit 3))
-- "-(3)"
pretty :: Expr -> String
pretty (Lit n)   = show n
pretty (Add a b) = "(" ++ pretty a ++ " + " ++ pretty b ++ ")"
pretty (Neg a)   = "-(" ++ pretty a ++ ")"
-- ANCHOR_END: pretty
