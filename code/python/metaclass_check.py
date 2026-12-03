"""Metaclass as a class-creation-time check.

A metaclass runs when the `class` statement is executed, so it can reject an
incomplete definition before any object of that class exists.
"""


class RequiresCombine(type):
    """Reject classes that do not define `combine`."""

    def __new__(mcls, name, bases, ns):
        cls = super().__new__(mcls, name, bases, ns)
        if not hasattr(cls, "combine"):
            raise TypeError(f"{name} 没有定义 combine")
        return cls


class Money(metaclass=RequiresCombine):
    def __init__(self, cents: int) -> None:
        self.cents = cents

    def combine(self, other: "Money") -> "Money":
        return Money(self.cents + other.cents)

    def __repr__(self) -> str:
        return f"Money({self.cents})"


print("Money 创建成功:", Money(1).combine(Money(2)))

try:
    class Rate(metaclass=RequiresCombine):
        pass
except TypeError as exc:
    print("Rate 被拒绝:", exc)
