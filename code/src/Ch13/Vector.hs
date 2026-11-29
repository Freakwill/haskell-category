-- | Chapter 13: vector arithmetic on @Data.Vector@, boxed and unboxed.
module Ch13.Vector
    ( dot
    , dotTrunc
    , udot
    , vscale
    ) where

import qualified Data.Vector         as V
import qualified Data.Vector.Unboxed as U

-- ANCHOR: dot
-- | Dot product with an explicit length check: a size mismatch is an error,
-- not a silent wrong answer.
dot :: Num a => V.Vector a -> V.Vector a -> a
dot xs ys
    | V.length xs /= V.length ys = error "dot: length mismatch"
    | otherwise = V.sum (V.zipWith (*) xs ys)

-- | Dot product without the check: 'V.zipWith' keeps the shorter side, so
-- a size mismatch silently produces a wrong value.
dotTrunc :: Num a => V.Vector a -> V.Vector a -> a
dotTrunc xs ys = V.sum (V.zipWith (*) xs ys)

-- | The same dot product on unboxed storage: same code, 'V.' replaced by 'U.',
-- elements packed contiguously with no pointer indirection.
udot :: (U.Unbox a, Num a) => U.Vector a -> U.Vector a -> a
udot xs ys
    | U.length xs /= U.length ys = error "udot: length mismatch"
    | otherwise = U.sum (U.zipWith (*) xs ys)

-- | Scale a vector by a constant, elementwise.
vscale :: Num a => a -> V.Vector a -> V.Vector a
vscale c = V.map (c *)
-- ANCHOR_END: dot
