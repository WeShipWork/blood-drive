# Psychoscript

This folder is a copy of `blood/psychoscript` from https://github.com/anomalyco/psychoscript, commit
`430022e57b26604c9ea329e3c05abd0f8b3e83ba`, under the MIT license in `LICENSE`. The Unicode data in
`src/builtin/normal_data.blood` and `src/builtin/case_data.blood` is under `LICENSE-UNICODE`.

It is a copy because of the changes below, and because `blood pkg add` of Blood 0.0.25 refused a repository with a
symbolic link in it.

Cua Driver runs scripts on QuickJS, which has the whole language. The original of this engine leaves out a part of it,
so the copy has changes. A comment that starts with `Blood Drive:` stands at each change that a reader could miss. The
tests are in `../engine_tests.blood` and `../language_tests.blood`. The expected values of the second file come from Node.

## New files

| File | What it adds |
| --- | --- |
| `src/vm/proxy.blood` | `Proxy` with all 13 traps and their rules, `Proxy.revocable` |
| `src/vm/subclass.blood` | Classes that extend a built-in class such as `Array`, `Map` or `Promise` |
| `src/builtin/eval.blood` | `Function` and its three companions, `eval` |
| `src/builtin/language.blood` | `__proto__` and its companions, `escape`, `WeakRef`, `FinalizationRegistry`, exact digits for numbers |
| `src/builtin/local_date.blood` | The time zone of the computer, and dates as people write them |
| `src/builtin/normal.blood`, `normal_data.blood` | `String.prototype.normalize`, Unicode 17 |
| `src/builtin/case_data.blood` | Characters whose upper case is more than one character, Unicode 17 |

## Changes to the language

- **Objects** can point at each other and at themselves. The original refuses a circle.
- **Symbols:** a script can make them, and use them as keys. The built-in ones steer spread, matching and conversion.
- **Classes:** `#private` fields, methods and accessors, `static { }` blocks, `new.target`, any constructor as a parent.
- **Functions:** `new` works on a plain `function`, a function in a block is also there after the block, and
  `Function.prototype.toString` gives the source.
- **Code that is not strict:** a refused write goes unnoticed, an assignment without a declaration makes a global, `this`
  is the global object, and octal escapes work.
- **Boxes:** `new Number(1)`, `Object('text')` and the like.
- **Array methods** work on anything with a length, and a hole stays a hole.
- **Iterators:** the engine does not call `return` when an iterator is at its end or its `next` failed.

## Changes to memory, time and safety

- `src/vm.blood`: the engine looks at the clock and the heap after 64 instructions instead of 4096.
- `src/vm.blood`: at most 120 built-in functions that run code of the script can be open at one time. Deeper recursion
  through getters, conversions and callbacks ends with a `RangeError` before the stack of the thread ends.
- `src/vm.blood`: the engine frees memory only between two instructions and never while a built-in function runs code of
  the script. The original also frees it there, and with it values that the function still holds, for example in
  `JSON.parse` with a reviver. A script that makes more than 8 times its heap limit of garbage in one such call gets the
  memory error.
- `src/vm/gc.blood`, `src/vm/heap.blood`: all places are used again: variables that closures hold, elements, iterators,
  accessors, large integers and property names. So the heap limit also bounds the memory of the process.
- `src/vm/gc.blood`: the string and pattern literals of a program stay alive. The original frees the ones outside ASCII.
- `src/builtin/web.blood`: `structuredClone` stops at a depth of 1000.
- `src/builtin/json.blood`: `JSON.stringify` stops when its text passes the limit for strings, not after it is whole.
- `src/vm/value.blood`: a BigInt has at most 131,008 bits.
- `src/builtin/normal.blood`: `normalize` asks for time and memory while it takes a text apart, because one character can become 18.
- `src/builtin/eval.blood`: the compiler reaches `eval` through a global named `%eval`, and a script can call it too. Wrong
  arguments are a `TypeError`.

## Differences from the language

The test "a difference from the language is loud or harmless" holds each of these.

These stop the script with an error that names the cause:

- `eval` cannot read the locals around it. The error says how to pass a value.
- `with` is not there. QuickJS has it.
- `Intl` is not there. QuickJS has none either. `toLocaleString` writes American English.
- A date text can use the zone of the computer or UTC. Another `timeZone` is a `RangeError`.
- An array-like object can have at most 4,294,967,295 elements.
- A property of a promise that nobody awaited is an error that tells the script to use `await`.

These go on with another value:

- `var` in the text of `eval` makes a global, also inside a function. A loop in that text has no value.
- `arguments` keeps what the caller gave when the function assigns to a parameter, and the other way round. In strict
  code the language does the same.
- `JSON.stringify` of an error gives its name and its message, where the language gives `{}`.
- `JSON.parse` of an object answers the object, where the language throws.

## To update

The tests of Psychoscript (`src/**/*_tests.blood`), its host package and its C library are not here. `package.blood`
takes `regex` from `../regex`, the commit that Psychoscript names in `deps.sh`.

Compare the new commit with the one above, and put the differences into this copy with a three-way merge. Then run
`blood test script/engine_tests.blood script/language_tests.blood` in `driver/`.
