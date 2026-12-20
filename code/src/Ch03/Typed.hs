-- | 第 3 章 3.6 节：简单类型 λ 演算的组合子与它们的类型。
module Ch03.Typed
    ( i
    , k
    , s
    , skk
    ) where

-- ANCHOR: combinators
-- | I 组合子：A -> A。
i :: a -> a
i x = x

-- | K 组合子：A -> B -> A。
k :: a -> b -> a
k x _ = x

-- | S 组合子：(A -> B -> C) -> (A -> B) -> A -> C。
s :: (a -> b -> c) -> (a -> b) -> a -> c
s f g x = f x (g x)

-- | SKK 等于 I：三条"公理"里的前两条已经推出第三条。
skk :: a -> a
skk = s k k
-- ANCHOR_END: combinators
