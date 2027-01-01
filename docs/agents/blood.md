# Blood in this driver

What cost us time with Blood 0.0.30. `blood guide` and the `blood` skill cover the language itself. Run `blood` inside `driver/`.

## Numbers from outside

- **Arithmetic that overflows ends the program**, and with it the app that serves all agents. Give a number from an agent a limit before you calculate with it.
- **`parse_f64` reads `nan` and `inf`**, `clamp` lets NaN through, and NaN in an answer is no JSON. Read a number with `number_in` or `a.real`, which give nothing for these.
- **`to_u32()` wraps around** and reports nothing. `to_i64()` of a large `f64` stops at the largest number.

## Services

- **macOS calls** live in a `shareable extern service`. `./drive contract` finds each one and puts it into the bundle `Native`, so a new service needs no other registration. It works only where the root provides `std.Unsafe`, which `main` does.
- **New symbols and frameworks** go into `driver/package.blood`, one on each line, so that two branches merge.
- **A function that macOS calls (`@c_fn`)** can use only services whose functions have real symbols. One with `@indirect` is refused there: name the symbol, and add its framework to `driver/package.blood`. It goes into the program of each system, so its body stands inside of `if std.os.target() is ...`. Without that, `blood check` passes, and the link of each unit test on another system fails with "Undefined symbols".
- **A struct of four floats by value** does not reach macOS: `CGImageCreateWithImageInRect` got a wrong rectangle and gave nothing. Declare four `f64` in its place. A struct behind `mut` works.
- **A C function that wants a pointer to a number or a struct** needs a slice behind `@ptr`, as `@ptr seconds: [i64]` in `wanted.blood`. With a plain `mut seconds: i64` or a plain `i64`, `localtime_r` read address 0 or the number itself and the app ended (SIGSEGV).
- **`std.sys.Env` is not shareable**, so tools do not have it. The app reads the environment at the start, in `run_app`, and keeps what tools need in `State`.
- **`std.sys.Process.run` fails with two errors**: `std.sys.IoError` when the program did not start and `std.sys.Nonzero` when it ended badly. Catch both.

- **A command that runs into `timeout_ns` loses what it printed.** `run_bytes` does too. When you need the first lines, let the program end itself with `alarm` and look for the signal 14.
- **`run_self` in `cf.blood`** starts our own program with a hidden command. Use it for a macOS call that can block, that is not safe on a thread, or that answers only a new process.

## Threads

- A `fork` takes a bare `Shared` value and integers. Take a struct apart before the fork: a struct around a `Shared` does not compile there.
- The task that `fork` returns is linear. Join it on every path.
- Only `main` and a test may provide `std.tasks.PoolTasks`. Everything else says `needs { std.tasks.Tasks }`; `World` holds it.
- Blood lets as many threads run at once as the Mac has processors. A thread that waits in a call of macOS counts as running: a semaphore, `kevent`, an accessibility request. Waits of Blood (`Channel`, `Mutex`, most of `std.sys`) do not count. Five recorded agents on a machine with four processors kept every new connection out for ten seconds, also `blood-drive stop`. `serve` therefore starts itself again with `BLOOD_THREADS=200` in its environment. Blood reads that word from the start of the process, so `setenv` does nothing.
- A `fork` runs inline when the process has no thread left. A thread that waits for the thread that started it then waits forever, so give such a wait a limit, as `ScriptGate` does.
- Write `std.sync.Channel` and `std.sync.Atomic`; only `Mutex` and `Shared` have short names.
- The thread of an agent has no autorelease pool of its own, and what Foundation hands out would stay until the connection closes: 0.4 MB for each `list_apps`. The server puts a pool around each call. Put one more around a loop that reads many files.
- `std.sync.Semaphore` has no order: a thread that takes and gives it without a pause kept another one out for more than 30 seconds. For turns between agents use `Gates` (`driver/base/gates.blood`), which lets them in as they came. Let no thread sleep for long in a wait of Blood: it looks around some 20 times a second. Three such threads took the resting app from 14 to 63 wakeups a second (`ri_pkg_idle_wkups` of `proc_pid_rusage`), so they sleep on a semaphore of macOS (`rouse`).
- `fork { work(x.share()) }` needs `move x` in the signature of `work`, and `work` releases it. With a borrowed parameter the compiler says `linear_not_consumed` about the task and not about the parameter.
- Hold the lock (`d.with`) only for memory. Do macOS calls outside it, because one blocked app can hold a call for two seconds. `d.act` is the queue for input of all agents: put only the sending into it, and wait for the effect outside. `d.queue("app 812")` is a queue for one app. Work in there may call `d.act`, and never the other way round.

## Blocks for macOS

The `objc` package makes blocks on one thread only. `Answer` in `driver/mac/cf.blood` lays out a block by hand for calls that answer later. It is never freed: macOS uses the block for a moment after it gives the answer, and freeing it crashed the app.

## Long messages

After each piece of a message, look only at the new bytes (`ends_line` in `socket.blood`). A look at all bytes made 30 megabytes take two minutes.

## Small traps

- `a[1..n].split("/")[0].clone()` is refused as a view that escapes. Clone the slice first and keep the list in a name.
- `if d.with { … } {` does not compile. Write `if d.with({ … }) {`.

- All files share one namespace. Give constants a prefix, as `AT_` in `tree.blood`. A second `HELP` does not compile.
- A linear value must end on each path, also on the early way out of `x ?? return …`.
- A `for` over a list borrows it to the end of the scope when a `defer` holds the loop. A later `push` is then refused.
- A function that takes a block and stands in the header of `match` or `if` needs round brackets: `match d.with({ mut st => … })`.
- `catch` on an `if` expression does not catch a call inside it. Put the calls into a function with `fails`, and use `?` there.
- A name that a `match` arm takes out of a borrowed enum is borrowed too. Return its `.clone()`.
- `..r` in a struct moves out of a borrowed `r`. Write `..r.clone()`.
- `std.text.lower` knows all of Unicode.
- A `priv fn` with a dot in its name (`Pose.of`) is callable in its own file only. Without a dot, all files see it.
- `[a, b]` is a fixed array. Write `let x: Vec<T> = [a, b]` when you push to it later.
- A number in a tuple or in a list needs its type: `for x in [1.0f64, 0.0]`.
- A closure that uses a `str` from outside cannot also have a result of a generic type. Give the function one fixed type, as `Desk.cursor` does.
- `s[i..].byte(0)` traps when `i` lies inside a character. To look at each byte of a text, take `std.bytes.of_str(s)` once.
- BSD `sed` has no `\b`. Rename a word with `perl -pi -e`.
- `"$$"` is a literal dollar sign.
- A wrapper with a generic result that calls its closure in one branch and passes it on in the other, such as `keep_from_menu<R>`, is refused with `view_escapes` as soon as the closure uses borrowed inputs. Give the wrapper one fixed result, or let the caller choose the branch, as `Press.run` does.
- A closure inside a closure is refused. Name the inner one as a function, for example a method of `State` for the inside of `d.with`.
- A closure type can only pass errors on (`fails E`), and can name neither one error nor `needs`. For a closure that fails with `WireFault`, let it return `Result<(), WireFault>` and write `{ mut x, h => try { … } }`.
- A closure without inputs that begins with `let` or `while` is refused with "`let` is a keyword". Write `d.copying({ => … })`.
- A closure at the end of a call cannot stand bare in the head of an `if` or a `for`. Write `if d.with({ mut st => … }) { … }`.
- A closure in a `let` is a `fn(T) -> R`, and a parameter written `f: (T) -> R` does not take it. In a test of a function with such a parameter, write the closure at each call: `let got = rows_in_view(kids, rows, seen) { a, b => a == b }`, then `assert got == want`.
- `.None` in a `match` inside a closure needs its type: `Option<i64>.None`, or a `let` with a type.
- `[…]` with constant items is an array, and an array has no `contains`. Use a `match`, or give the `let` the type `Vec<str>`.
- `std.sys.Fs.stat` tells about a link itself. Resolve the path first when the file behind it matters.
- A test of waiting needs no waiting: put `std.sys.Clock.Test` into the inner `provide`, beside `Native`. Its `sleep` moves the clock at once. In the outer one it collides with `std.sys.Host`.
- Read the clock once for each question. In `while now() < end { sleep(end - now()) }` the end can pass between the two reads, and the time below zero is a trap. Use `time_left(end)`.
- A test that needs files, the clock or processes stands in `provide { std.sys.Host, std.Unsafe } { provide { Native } { … } }`. A `?` there skips a `close`, so write `defer { d.close() }`.
- `std.json.Value.get_view` gives the last of two members with one name, and another reader can take the first. A check for safety must look at both.
- `blood lint` exits with 0 when it only has advice, so read its output.
- `std.tasks.scope_token()` works only inside the text of `scope { … }`, not in a function that the scope calls. A task in a function of its own looks at a flag in `State` that ends it, as `st.ending` does.
- `std.os.host_cpu()` is a call at run time, and `std.os.target()` is not. In a loop over numbers it cost more than the numbers. Ask once outside of the loop.
- `std.simd.f32x8.fma` becomes one library call for each number in a `generic` build for x86_64. Use `mul` and `add` there (`plus` in `vision/runner.blood`): that and the line above made the add-on ten times faster.
- A layer of your own can go into `provide` of a helper, until something behind it asks `host_cpu`. Then the compiler wants it in `main`.
- A file in a ZIP archive is bare deflate: `std.compress.deflate.inflate_raw`. `inflate_into_exact` wants the header and the checksum of zlib, and says so nowhere.
- `Vec.insert` fails with `NotFound`. Handle it, or build the list in order.
- Drop an error with `?? ()`. Lint refuses an empty `catch`.
- A `///` comment must stand directly above an item. Use `//` everywhere else.
- **A closure that is an argument of a method cannot use the receiver** (`call_aliases`, from Blood 0.0.26 on). `found.filter({ f => !found.any(..) })` is refused. Clone the list into a local first, and use the local inside the closure.
- **Each package that the code names must stand in `deps`** of `driver/package.blood` (`undeclared_dep`, from Blood 0.0.26 on), also one that another dependency already brings, as `regex` under `psychoscript`.
- **A new Blood version**: change `mise.toml`, run `blood pkg update` in `driver/` and `vision/`, then `blood rewrite --to NEW --from OLD`, then `./drive check`. Change `ARG BLOOD` and its two hashes in the three Dockerfiles under `tests/`, from `SHA256SUMS.txt` of the release.

## The script engine

`driver/script/psychoscript` is a changed copy; its `ORIGIN.md` lists the changes and the differences from JavaScript.

- Ask Node before you say how JavaScript behaves when writing rows for `language_tests.blood`.
- A built-in function keeps values in plain Blood variables, where the collector does not see them. So the collector runs only while no built-in function is open. Keep it so.
- To find a value that the collector frees too early, make a scratch copy that collects at every check, and run the same scripts through both.
- A handler that waits for the driver runs on the engine's own thread. An answer that cannot fit must stop the script: as an error that a script can catch, it makes a loop repeat the action.

## When the app is gone

A trap, such as an index outside a list or `0 - 1` in a `u64`, ends the whole app with status 101. macOS writes no crash report for it, and an agent only sees that the connection closed. `log show --predicate 'process == "runningboardd" AND eventMessage CONTAINS "work.weship.blood-drive"'` has the line `termination reported by launchd (0, 0, 25856)`: 25856 is 101 times 256. Open the app with `open -g -j --stderr FILE` to read the message of the trap.

## The registry

`driver/base/registry.blood` is made by `./drive contract` (`tools/contract_build.blood`). Git joins both sides of a merge in this file, which gives text that is close and not always right. Run `./drive contract` after each merge.
