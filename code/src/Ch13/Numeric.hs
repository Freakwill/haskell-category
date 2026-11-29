-- | Chapter 13: matrix product on @Data.Vector@ and numerical differentiation
-- by finite differences.
module Ch13.Numeric
    ( transpose
    , matVec
    , matMul
    , forwardDiff
    , centralDiff
    ) where

import qualified Data.Vector as V
import qualified Ch13.Vector as CV

-- ANCHOR: matvec
-- | Matrix-vector product: each row dotted with the vector.
matVec :: Num a => V.Vector (V.Vector a) -> V.Vector a -> V.Vector a
matVec rows x = V.fromList [ CV.dot r x | r <- V.toList rows ]

-- | Matrix transpose.
transpose :: V.Vector (V.Vector a) -> V.Vector (V.Vector a)
transpose xs
    | V.null xs = V.empty
    | otherwise = V.fromList
        [ V.fromList [ r V.! j | r <- V.toList xs ]
        | j <- [0 .. V.length (V.head xs) - 1]
        ]

-- | Matrix product A B: row i of A dotted with column j of B.
matMul :: Num a => V.Vector (V.Vector a) -> V.Vector (V.Vector a) -> V.Vector (V.Vector a)
matMul a b =
    V.fromList
        [ V.fromList [ CV.dot r c | c <- V.toList (transpose b) ]
        | r <- V.toList a
        ]
-- ANCHOR_END: matvec

-- ANCHOR: diff
-- | Forward difference: (f (x + h) - f x) / h.
forwardDiff :: (Fractional a, Ord a) => (a -> a) -> a -> a -> a
forwardDiff f x h = (f (x + h) - f x) / h

-- | Central difference: (f (x + h) - f (x - h)) / (2h).
centralDiff :: (Fractional a, Ord a) => (a -> a) -> a -> a -> a
centralDiff f x h = (f (x + h) - f (x - h)) / (2 * h)
-- ANCHOR_END: diff
