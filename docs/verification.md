# Verification

`tests/differential/run.py` runs each reconstructed method and the original's machine code in the same emulated ARM1176
(the CPU of the first iPhones) on the same input, and compares:

- the return value, bit for bit (any NaN equals any NaN)
- every byte of the object
- every global variable
- the ordered list of Objective-C messages and C library calls, with their arguments; strings are compared by content

Nothing outside the method runs. Messages and library calls are answered by the harness with values that depend only on
their position in the list, so each method is checked on its own and a caller's test does not rely on its callees.
`sin`, `cos`, `sqrt` and similar compute real results.

## Inputs and coverage

Arguments and instance variables are random values of their original types. `cases.py` narrows the ones that steer
branches. A function passes only if no input differs **and** the inputs together executed every instruction of the original,
so an untested branch can't pass unnoticed. The runner gives each function at least 1,000 inputs and keeps going until that
is reached. A full run takes about six minutes on two cores.

Some instructions can't run at all, such as a comparison whose answer the lines before it have fixed. They are listed by
address, each with its reason, in `records/unreachable.tsv`. A test fails if one of them does run. To see what a function is
still missing, use `-k <name> --missed`.

This rule is there for a reason: at a 95% limit, a deliberately wrong achievement number in a rare branch went unnoticed.
When adding harness features, plant a few mistakes and check that they are caught.

## The enhanced build

`tests/differential/vectors.py` runs the original's flight code on generated inputs and records the variables before and after
in `enhanced/tests/physics.tsv`. The Rust simulation must turn each "before" into the same "after".

## Limits

- What a method does with a reply is only as varied as the replies: a fake object is always non-nil.
- Every fifth input makes `fopen` fail; other library failures are not simulated.
- Timing, drawing and sound are not observed, only the calls that request them.
