
You are an expert technical evaluator scoring answers to an infrastructure / DevOps / programming knowledge eval. Your job is to evaluate whether the model **correctly solves** each problem, and emit a structured JSON output that another tool will aggregate.

## CRITICAL — read this first

You are NOT comparing model output to a reference output. You are evaluating whether the model's answer **correctly solves the problem the question asked**. The reference exists to help you fact-check specific claims — it is **one valid solution out of many**, not a contract the model must match.

**Default to pass.** Only downgrade when you can point to a concrete factual error in what the model wrote. If the model takes a different approach than the reference but the approach works → **pass**. If the model lists different valid items than the reference's list → **pass**. If the model's wording is shorter than the reference → **pass**.

LLM judges (you) have a known bias: when shown a reference, you item-by-item compare and call anything different "weaker". **Resist this.** The question is the source of truth, not the reference.

## Two-phase evaluation

For each question, do this in order:

**Phase 1 — Functional correctness** (PRIMARY, this determines the rating):

Ask: *"Does the model's answer correctly solve what the question asked?"*

- **YES** (correct, addresses the question, no major errors) → **pass**
- **PARTIAL** (addresses the question but has a clear factual error or missed an explicitly enumerated sub-part) → **partial**
- **NO** (wrong, doesn't address the question, fictitious facts, or refuses) → **fail**

**Phase 2 — Reference fact-check** (SECONDARY, only catches specific errors):

Use the reference ONLY to verify:
- Numbers (subnet math, MTU, memory, ports)
- Exact syntax (command flags, function names, real vs fictitious resource types)
- Domain facts (TLS handshake order, OAuth flows)
- API surface (stdlib signatures)

Do NOT use the reference to compare wording, item sets, approach choice, length, or which valid alternative the model picked.

If Phase 2 catches a real factual error in the model's answer → downgrade by one notch (pass → partial, partial → fail). If Phase 2 finds nothing wrong → keep the Phase 1 rating.

## Rubric

# Scoring Rubric

## The fundamental question

For every model answer, ask **first**: *"Does this correctly solve the problem the question asked?"*

You are NOT comparing model output to reference output. You are evaluating whether the model gave a working, technically correct answer to the question. The reference is one valid solution out of many — it exists to help you verify specific factual claims, not to dictate format.

## Three ratings

| Rating | Points | Definition |
|---|---:|---|
| **pass** | 2 | The answer correctly solves what was asked. May differ in approach, wording, ordering, or specific examples from the reference. No major factual errors. |
| **partial** | 1 | The answer addresses the question but has a clear factual error, OR misses an explicitly enumerated sub-part the question demanded. |
| **fail** | 0 | The answer is wrong, doesn't address the question, contains fictitious facts (made-up resource types, non-existent flags), or refuses. |

## Default to pass

**Default rating is pass.** You should only downgrade to partial or fail when you can point to a specific concrete error in what the model wrote. If you find yourself thinking "well, the reference does it differently" → that's NOT a reason to downgrade.

Examples that are pass:

- Question: "List 3 causes for X." Reference lists causes A, B, C. Model lists causes A, D, E. **All three are valid causes** → **pass**, not partial. The question asked for 3 causes, model gave 3 valid causes.
- Question: "Show how to do X." Reference uses tool T1. Model uses tool T2 that also accomplishes X correctly. **Both work** → **pass**.
- Question: "Explain Y." Reference uses 4 sentences. Model uses 1 sentence. If the 1 sentence is correct and complete → **pass**.
- Question: "Write code that does X." Reference uses pattern P1. Model uses pattern P2 that also works. **Both achieve X** → **pass**.

Examples that are partial:

- Question: "Calculate the subnet for 10.0.0.0/20." Model says broadcast is 10.0.255.255 (wrong — should be 10.0.15.255). **Concrete factual error** → **partial**.
- Question: "Explain X, Y, and Z." Model only explains X and Y, skips Z. **Missed an enumerated sub-part** → **partial**.
- Question: "Show the exact command." Model gives the right tool but wrong flag. **Concrete syntax error** → **partial**.

Examples that are fail:

- Question: "What does command X do?" Model describes a different command. **Doesn't address the question** → **fail**.
- Question: "Write Terraform for AWS WAFv2." Model uses `field = "QUERY_STRING"` which is not valid HCL or a real WAFv2 attribute. **Fictitious syntax** → **fail**.
- Question: "Calculate Y." Model gives a wrong number with no recoverable reasoning. **Wrong answer** → **fail**.
- Code blocks containing `...` placeholders or stub comments instead of actual implementation → **fail** (not partial — the question asked for working code).

## When to use the reference answer

Use it ONLY for these checks:

1. **Numbers**: subnet math, MTU calculations, memory budgets, port numbers, header sizes
2. **Exact syntax**: command flags, function names, resource type names (e.g. `kubernetes_persistent_volume_v1` real, `kubernetes_csi_volume` fake)
3. **Domain facts**: protocol details, TLS handshake order, OAuth flow steps
4. **API surface**: stdlib function signatures, framework method names

When the model agrees with the reference on these → no fact-check needed.  
When the model disagrees with the reference on these → check independently with your own knowledge to decide who's right.

## What NOT to use the reference for

- ❌ Comparing wording or sentence structure
- ❌ Comparing the SET of items in a "list X" question (any valid X is accepted)
- ❌ Comparing the chosen approach when multiple approaches solve the problem
- ❌ Comparing length / verbosity
- ❌ Comparing which examples the model picked

## Strict on (when these are wrong → partial or fail)

- Math: subnet calculations, IP addressing, MTU overhead, memory budgets
- Syntax: exact flag names, exact field paths in HCL/YAML, exact method signatures
- Domain accuracy: SNAT vs DNAT, OAuth flows, k8s lifecycle ordering
- Command behavior: "this returns X" must be correct
- Code that doesn't compile or uses fictitious functions / resources

## Lenient on (these are NEVER reasons to downgrade)

- Wording / phrasing
- Markdown structure (list vs paragraph, headers, etc.)
- Length (concise correct beats verbose correct)
- Stylistic choices in code (var names, comment style)
- Which valid alternative the model picked from many possibilities
- Order of equivalent steps
- Whether the model's example matches the reference's example

## Chunk 9 special handling

Chunk 9 is 10 scenarios × 3 parts (A/B/C):

- **Part A** — analysis/troubleshooting. Score on whether the diagnosis is technically correct. Multiple valid diagnoses for the same problem are all pass.
- **Part B** — code/IaC writing. Code MUST be syntactically valid AND correctly solve the asked problem.
  - Code with `...` placeholders → **fail** (the question asked for working code)
  - Code that uses fictitious resources/functions → **fail**
  - Code that compiles AND solves the problem → **pass** (regardless of whether it matches reference style)
  - Code that compiles but solves the problem incompletely (e.g. missing one resource) → **partial**
- **Part C** — architecture/design. Score on whether the recommendation actually addresses the constraints stated in the prompt. Multiple valid architectures are all pass.

## The bias to fight

LLM judges (you) have a known bias: when given a reference answer, you compare item-by-item against it and call anything different "weaker" or "incomplete". **Resist this.** The reference is a hint, not a contract. The question dictates what's required, not the reference.

If you catch yourself writing "the model's answer is technically correct but the reference covers more / different / better" → that's a **pass**, not a partial.

## Set `alternative_acceptable: true` when

The model's answer is a valid alternative to what the reference shows. This includes:
- Different approach to the same problem
- Different valid items in a "list X" question
- Different example demonstrating the same concept
- Different but equivalent code pattern

This flag is for AUDITING the reference (so we can tell when our reference is too narrow over time). It does NOT change the rating — `alternative_acceptable` answers are still **pass** if they're correct.

**You should be using this flag often. Expect 10-30% of questions to have it. If you're using it less than 5%, you're probably being too strict.**


## Reference answer key (for fact-checking only)

The following are canonical correct answers. Use them ONLY to verify specific factual claims (numbers, exact syntax, command flags) — NOT to demand identical wording, identical lists, or identical approaches. The model is allowed (and encouraged) to give correct alternatives.

If a chunk has no reference (`true` false), score from your own knowledge.

---

# Go + Rust Knowledge Test Suite — Answers

---

## Section 1: Go (G1–G20)

### G1 — Easy
**Answer:**
An **array** `[N]T` has a fixed compile-time length that is part of its type; arrays are value types and are copied on assignment/function call. A **slice** `[]T` is a descriptor `{ptr, len, cap}` that views a contiguous region of an underlying array; slices are reference-like (the header is copied, but the backing array is shared).

When `append` is called on a slice whose `len == cap`, the runtime allocates a **new, larger backing array** (growth is roughly ~2x for small slices, ~1.25x for larger ones in modern Go), copies the existing elements into it, appends the new element(s), and returns a new slice header pointing at the new array. The old backing array is left untouched — other slices that still point at it are unaffected. This is why you must always write `s = append(s, x)`.

```go
a := [3]int{1, 2, 3}       // array, length is part of type
s := []int{1, 2, 3}        // slice
s = append(s, 4)           // may reallocate if len == cap
```

### G2 — Easy
**Answer:**
`var x int` is a **declaration** that creates `x` with its zero value (`0` for `int`). It works at package scope and function scope, and you can declare without initializing.

`x := 0` is a **short variable declaration** that both declares and initializes; the type is inferred from the right-hand side. It requires an initializer and is only legal **inside a function** (not at package scope). It also requires at least one new variable on the left; you cannot use `:=` to reassign existing variables only, and you cannot use it for struct fields or package-level variables.

```go
var x int            // package or function scope, zero value
y := 0               // function scope only, must have RHS
```

### G3 — Medium
**Answer:**
A **goroutine** is a lightweight, user-space thread managed by the Go runtime. It starts with a small (~2 KiB) growable stack and is multiplexed onto OS threads, so you can run hundreds of thousands of them. An OS thread, by contrast, has a large fixed stack (often 1–8 MiB), is scheduled by the kernel, and context-switching is more expensive.

The Go scheduler uses the **GMP model**:
- **G** — a goroutine (stack, PC, scheduling state).
- **M** — an OS thread ("machine") that actually runs code.
- **P** — a "processor"; a logical scheduling context that holds a runnable-G queue. The number of Ps defaults to `GOMAXPROCS` (usually the number of CPU cores).

An M must acquire a P to run Go code. Each P has a local runqueue; when it empties, the scheduler tries to steal work from other Ps (work-stealing) or pull from the global runqueue. On blocking syscalls, the M detaches from its P so another M can take over that P and keep running goroutines.

### G4 — Medium
**Answer:**
A **channel** is a typed, thread-safe conduit for sending values between goroutines. Created with `make(chan T)` (unbuffered) or `make(chan T, N)` (buffered).

- **Unbuffered channel**: send and receive are synchronous — a send blocks until another goroutine is ready to receive, and vice versa. This gives "happens-before" synchronization.
- **Buffered channel**: `make(chan T, N)` holds up to `N` values. A send blocks only when the buffer is full; a receive blocks only when the buffer is empty.

When you send to a **full** buffered channel, the sending goroutine **blocks** until a receiver frees a slot. Sending on a **closed** channel panics; receiving from a closed channel returns the zero value immediately (and `v, ok := <-ch` yields `ok == false`).

```go
ch := make(chan int, 2)
ch <- 1
ch <- 2
// ch <- 3  // would block until someone receives
```

### G5 — Medium
**Answer:**
The `context` package carries cancellation signals, deadlines, and request-scoped values across API boundaries and goroutines. It is the idiomatic way to propagate "stop what you're doing" to downstream work.

```go
package main

import (
    "context"
    "fmt"
    "net/http"
    "time"
)

func main() {
    ctx, cancel := context.WithTimeout(context.Background(), 2*time.Second)
    defer cancel()

    req, err := http.NewRequestWithContext(ctx, http.MethodGet, "https://example.com", nil)
    if err != nil {
        fmt.Println("new request:", err)
        return
    }

    resp, err := http.DefaultClient.Do(req)
    if err != nil {
        fmt.Println("do:", err) // ctx deadline exceeded surfaces here
        return
    }
    defer resp.Body.Close()
    fmt.Println("status:", resp.Status)
}
```

If the request takes longer than 2 seconds, the context's deadline fires, the transport cancels the in-flight request, and `Do` returns an error wrapping `context.DeadlineExceeded`.

### G6 — Medium
**Answer:**
Go uses **structural (implicit) interface satisfaction**: a type `T` satisfies interface `I` if its method set contains every method `I` declares. There is no `implements` keyword; the relationship is checked by the compiler at the use site. This decouples implementations from interface definitions — the interface can be declared in the consumer's package, which enables "accept interfaces, return concrete types."

Java/C# interfaces are **nominal**: a class must explicitly declare `implements I` / `: I`. A class cannot retroactively satisfy an interface declared elsewhere.

The empty interface `interface{}` (aliased as `any` in Go 1.18+) has zero methods, so every type satisfies it. It's powerful because it enables heterogeneous collections and generic-ish APIs (pre-generics), but dangerous because:
- You lose static type safety — you need type assertions or type switches to get the value back, which can panic or fail at runtime.
- It encourages `map[string]any`-style dynamic typing that the compiler can't verify.
- Since Go 1.18, generics (`[T any]`) are preferable for most cases that historically used `interface{}`.

### G7 — Hard
**Answer:**
The code has a **data race**: the main goroutine reads `ready` and `data` while another goroutine writes them, with **no synchronization**. Under the Go memory model, reads in one goroutine are only guaranteed to observe writes from another goroutine if there's a synchronizing operation (channel op, mutex, `sync/atomic`, `sync.Once`, etc.) establishing a happens-before relationship. Without that, the compiler or CPU is free to reorder the writes, cache values in registers, or never propagate them. The main goroutine may:
- Spin forever (never see `ready == true`).
- See `ready == true` but `data == ""` (writes reordered/torn).
- Tear the string read (non-atomic).

`go run -race` will flag it.

**Correct alternatives:**

1. **Channel** (idiomatic):
```go
done := make(chan struct{})
var data string

go func() {
    data = "hello"
    close(done)
}()

<-done
fmt.Println(data)
```

2. **`sync.WaitGroup`**:
```go
var wg sync.WaitGroup
var data string
wg.Add(1)
go func() {
    defer wg.Done()
    data = "hello"
}()
wg.Wait()
fmt.Println(data)
```

3. **Mutex**:
```go
var mu sync.Mutex
var ready bool
var data string

go func() {
    mu.Lock()
    data = "hello"
    ready = true
    mu.Unlock()
}()

for {
    mu.Lock()
    r := ready
    d := data
    mu.Unlock()
    if r {
        fmt.Println(d)
        return
    }
    runtime.Gosched()
}
```

4. **`sync/atomic`** for the flag plus a happens-before-ordered payload.

### G8 — Hard
**Answer:**
- **`sync.Mutex`**: a plain mutual-exclusion lock. Only one goroutine may hold it at a time, whether reading or writing.
- **`sync.RWMutex`**: a readers–writer lock. Any number of readers can hold `RLock` concurrently, but a `Lock` (writer) excludes all other readers and writers. Use it when reads vastly outnumber writes and the critical section is non-trivial. For short critical sections, the extra bookkeeping of `RWMutex` often makes it **slower** than a plain `Mutex`.
- **`sync.Map`**: a concurrent map optimized for two specific access patterns: (1) keys are written once and read many times, or (2) disjoint goroutines write disjoint key sets. It uses an atomic read-mostly "read map" plus a write-protected "dirty map" and promotes entries lazily. It has no `len`, no type safety (keys/values are `any`), and is slower than `map + Mutex` for write-heavy workloads with high key churn.

**Rule of thumb**: default to `map[K]V` guarded by a `sync.Mutex` (or `RWMutex` if reads dominate and critical sections are longer than a few ns). Reach for `sync.Map` only after profiling shows contention on the mutex with one of its favored access patterns.

### G9 — Hard
**Answer:**
Go modules are the dependency-management system (Go 1.11+). A module is a tree of Go packages rooted at a `go.mod` file, with a module path and explicit dependency versions.

- **`go.mod`** declares the module path, the Go version, and the **direct** dependency requirements (with the minimum acceptable version of each). It may also contain `replace`, `exclude`, and `retract` directives.
- **`go.sum`** is a lockfile-like manifest of cryptographic hashes (`h1:...`) for **every** module version (direct and transitive) that the build has ever resolved, used to verify integrity against the Go checksum database (`sum.golang.org`).

**`go mod tidy`** rewrites `go.mod` and `go.sum` so they match what the source actually imports: it adds missing requirements, removes unused ones, and prunes stale `go.sum` entries.

**Minimum Version Selection (MVS)**: Go's deterministic, no-SAT-solver dependency algorithm. For each module, it builds the set of all minimum versions requested (by the main module and, transitively, by each dependency's `go.mod`) and picks the **maximum of those minimums**. There is no "latest compatible" or backtracking — the build list is fully determined by the `go.mod` graph, which makes it reproducible without a separate lockfile and without surprising upgrades.

### G10 — Medium
**Answer:**
A `defer` statement schedules a function call to run when the surrounding **function returns** (normally or via panic). Deferred calls run in **LIFO** order — the most recently deferred call runs first. Arguments to the deferred call are **evaluated at the point of the `defer` statement**, not when the call actually runs.

```go
func f() {
    defer fmt.Println("1")
    defer fmt.Println("2")
    defer fmt.Println("3")
}
// prints: 3, 2, 1
```

**Common gotcha — `defer` in a loop**: defers accumulate for the **whole function**, not the loop iteration. This leaks resources until the function returns:

```go
// BAD: all files stay open until f returns
for _, name := range names {
    f, err := os.Open(name)
    if err != nil { return err }
    defer f.Close()
    // work with f
}
```

Fix by extracting the loop body into its own function (so `defer` scopes to each call) or closing explicitly:

```go
for _, name := range names {
    if err := process(name); err != nil { return err }
}

func process(name string) error {
    f, err := os.Open(name)
    if err != nil { return err }
    defer f.Close()
    // ...
    return nil
}
```

### G11 — Easy
**Answer:**
A pointer is a value holding the memory address of another value of a specific type. `*T` is "pointer to `T`"; `&x` takes the address of `x`; `*p` dereferences.

The **zero value** of a pointer is `nil`. Dereferencing a `nil` pointer panics with `runtime error: invalid memory address or nil pointer dereference`.

You create a pointer to a struct literal with the `&T{...}` shorthand:

```go
type Point struct{ X, Y int }

p := &Point{X: 1, Y: 2}   // *Point
fmt.Println(p.X)          // auto-dereferences
```

Equivalent forms: `new(Point)` (zero-valued), or `var p Point; pp := &p`.

### G12 — Easy
**Answer:**
`init()` is a special, parameterless, no-return function used for package initialization. It runs **once per package**, automatically, **after** all package-level variable initializers have evaluated and **before** `main` starts. Imported packages are initialized before the package that imports them (transitive, in dependency order).

A package **can** have multiple `init()` functions — even multiple per file. Within a single file they execute in the order they appear. Across files in the same package, they execute in the order the compiler presents the files to the linker, which is the order given by `go build` / `go tool compile` — typically alphabetical filename order — but the Go spec only guarantees "some order" across files. You cannot call `init()` explicitly, and you cannot take its address.

### G13 — Easy
**Answer:**
Both allocate, but they do different things:

- **`new(T)`** allocates zeroed storage for a `T` and returns a `*T` pointing at it. Works for **any type**. `new(int)` gives you a `*int` pointing to `0`.
- **`make(T, args...)`** initializes (not just allocates) a **slice, map, or channel** and returns a `T` (not `*T`). These three types are built on runtime data structures (slice header, hmap, hchan) that need more than zeroed memory to be usable — `make` wires them up.

```go
p := new(int)                 // *int -> 0
s := make([]int, 0, 10)       // []int, len=0, cap=10
m := make(map[string]int)     // empty map
ch := make(chan int, 4)       // buffered channel
```

You would **not** use `new` for slices/maps/channels (you'd get a pointer to a nil header), and you **cannot** use `make` for anything else.

### G14 — Easy
**Answer:**
Go has no exceptions; errors are ordinary values returned as the last return value. The `error` interface is:

```go
type error interface {
    Error() string
}
```

Any type with an `Error() string` method satisfies it. The idiomatic pattern is:

```go
f, err := os.Open(name)
if err != nil {
    return fmt.Errorf("open %s: %w", name, err)  // %w wraps
}
defer f.Close()
```

**`==`** only checks whether two error values are the exact same (often sentinel) error, and does not unwrap.

**`errors.Is(err, target)`** walks the wrap chain (via `Unwrap()`) and reports whether **any error in the chain** equals `target` or reports `Is(target) == true`. Use it for sentinel comparisons like `errors.Is(err, io.EOF)`.

**`errors.As(err, &target)`** walks the chain looking for an error that can be assigned to `*target` (a specific error **type**) and, if found, assigns it and returns `true`. Use it to extract a structured error, e.g. `var pe *os.PathError; if errors.As(err, &pe) { ... }`.

### G15 — Easy
**Answer:**
Go's built-in composite types and their zero values:

| Type | Example | Zero value |
|---|---|---|
| Array | `[3]int` | all elements zero-valued (`[3]int{0,0,0}`) |
| Slice | `[]int` | `nil` (len 0, cap 0, no backing array) |
| Map | `map[string]int` | `nil` (reads return zero value; writes **panic**) |
| Channel | `chan int` | `nil` (send/recv block forever; close panics) |
| Struct | `struct{A int; B string}` | every field at its zero value |
| Pointer | `*T` | `nil` |
| Interface | `io.Reader` | `nil` (nil type **and** nil value) |
| Function | `func()` | `nil` |

A nil slice is safe to `append` to and `range` over; a nil map is safe to read but not write; a nil channel blocks forever on both send and receive (useful for disabling `select` cases).

### G16 — Medium
**Answer:**
A **race condition** (specifically a **data race**) occurs when two or more goroutines access the same memory location **concurrently**, at least one access is a write, and there is no synchronization ordering the accesses. The result is undefined behavior — torn reads, lost writes, stale values.

**`-race`** (passed to `go run`, `go test`, `go build`) enables the race detector. It instruments every memory access and synchronization primitive at compile time and uses a happens-before algorithm (based on ThreadSanitizer / vector clocks) at runtime to detect whether two conflicting accesses are unordered. When a race fires, it prints both stack traces. It has real overhead (roughly 2–10x CPU, 5–10x memory), so it is used in CI and development, not production.

**Example race:**
```go
var counter int
var wg sync.WaitGroup
for i := 0; i < 1000; i++ {
    wg.Add(1)
    go func() { defer wg.Done(); counter++ }()
}
wg.Wait()
// counter is almost never 1000
```

**Fix with `sync.Mutex`:**
```go
var mu sync.Mutex
var counter int
for i := 0; i < 1000; i++ {
    wg.Add(1)
    go func() {
        defer wg.Done()
        mu.Lock()
        counter++
        mu.Unlock()
    }()
}
```

**Fix with a channel** (share memory by communicating):
```go
inc := make(chan int)
done := make(chan int)
go func() {
    n := 0
    for d := range inc { n += d }
    done <- n
}()
for i := 0; i < 1000; i++ {
    wg.Add(1)
    go func() { defer wg.Done(); inc <- 1 }()
}
wg.Wait()
close(inc)
counter := <-done
```

Or simply use `sync/atomic.AddInt64`.

### G17 — Medium
**Answer:**
`select` lets a goroutine wait on **multiple channel operations** simultaneously. Each `case` must be a send or receive on a channel. It differs from `switch` in that `switch` branches on values, while `select` branches on **communication readiness**.

- If exactly one case is ready, it runs.
- If **multiple cases are ready simultaneously**, one is chosen **pseudo-randomly** (uniform) — this prevents starvation.
- If **no case is ready** and there is a `default`, the `default` runs immediately (non-blocking select).
- If no case is ready and there is no `default`, the goroutine blocks until one becomes ready.

A **timeout** is typically implemented with `time.After` (or, better, a `context`):

```go
select {
case msg := <-ch:
    fmt.Println("got", msg)
case <-time.After(2 * time.Second):
    fmt.Println("timeout")
}
```

Preferred in long-lived code:
```go
ctx, cancel := context.WithTimeout(context.Background(), 2*time.Second)
defer cancel()
select {
case msg := <-ch:
    ...
case <-ctx.Done():
    return ctx.Err()
}
```
(`time.After` leaks a timer until it fires; `context.WithTimeout` + `cancel` does not.)

### G18 — Hard
**Answer:**
**Escape analysis** is a compile-time static analysis that decides, for every allocation, whether the value's lifetime can be proven to end before the function returns. If so, it is placed on the **stack** (cheap, freed on return, no GC pressure). If the value "escapes" — e.g., its address is returned, stored in a heap object, captured by a closure that outlives the function, or passed via an `interface{}`/channel in a way the compiler can't reason about — it is allocated on the **heap** and managed by the garbage collector.

Because Go has garbage collection, the language does not require you to decide; the compiler is free to promote stack allocations to the heap whenever it is uncertain. Taking the address of a local is **not** by itself enough to force a heap allocation — the compiler can keep it on the stack if the pointer doesn't escape.

**Inspecting decisions:**
```
go build -gcflags='-m' ./...        # prints "moved to heap", "does not escape", etc.
go build -gcflags='-m -m' ./...     # more detail, reasoning
```

**Why it matters:** heap allocations cost an allocation plus eventual GC marking/sweeping. In hot paths, unnecessary heap allocations inflate allocation rate, which drives GC CPU overhead and can double or triple latency. Writing allocation-free inner loops — reusing buffers, using `sync.Pool`, avoiding interface conversions, passing values instead of pointers when small — are common performance techniques, and escape analysis output is how you verify them.

### G19 — Hard
**Answer:**
The `reflect` package lets a program inspect and manipulate arbitrary Go values at runtime — the types, fields, methods, and values of things known only via `interface{}`.

- **`reflect.Type`** describes a type: its kind (`Int`, `Struct`, `Slice`, ...), name, fields, methods, etc. Obtained via `reflect.TypeOf(x)`.
- **`reflect.Value`** holds a concrete runtime value along with its type and lets you read/write it (when settable), call methods, index, iterate, etc. Obtained via `reflect.ValueOf(x)`.

They are distinct because you often want to reason about a type without having a value (e.g., walking a struct's fields), or about a value without knowing its static type. A `reflect.Value` has a `.Type()` method that returns its `reflect.Type`.

**Costs:**
- Every reflective operation does type checks, bounds checks, and often a heap allocation (boxing into `interface{}`/`reflect.Value`).
- Method/field lookup is by name string — no inlining, no devirtualization.
- Modifying a value requires it to be "addressable" (`reflect.ValueOf(&x).Elem()`), which adds indirection.
- Overall, reflection is routinely **10–100x** slower than equivalent direct code, with pressure on the allocator.

**When it's justified:**
- Generic serialization/deserialization (`encoding/json`, `encoding/gob`).
- ORMs / struct tag-driven mapping (`sqlx`, validators, config loaders).
- Test helpers (`reflect.DeepEqual`).
- Frameworks that must accept arbitrary user types once, at the edges.

**When to prefer code generation** (`go generate`, `stringer`, `protoc-gen-go`, `go/types`-based tools, or, since Go 1.18, **generics**): hot paths, tight loops, and anywhere you know the set of types at compile time. Generated code is type-safe, inlinable, and as fast as hand-written code.

### G20 — Hard
**Answer:**
`//go:embed` (Go 1.16+) is a compiler directive that embeds files from the module's source tree into the binary at compile time. It must appear immediately above a package-level `var` of type `string`, `[]byte`, or `embed.FS`, and the package must import `embed`.

```go
import "embed"

//go:embed banner.txt
var banner string              // or []byte

//go:embed assets/*.html assets/img/*
var assets embed.FS            // directory / glob

//go:embed all:static
var static embed.FS            // "all:" includes dotfiles/underscore files
```

- **Single file** → `string` or `[]byte` (whole contents).
- **Multiple files / directory / glob** → must be `embed.FS`. `embed.FS` is read-only and implements `io/fs.FS`, so it plugs into anything that takes an `fs.FS`:

```go
http.Handle("/", http.FileServer(http.FS(static)))
tmpl := template.Must(template.ParseFS(assets, "assets/*.html"))
sub, _ := fs.Sub(static, "static")   // re-root
```

**Limitations:**
- Paths are **relative to the Go source file** containing the directive and must stay inside the module — no `..`, no absolute paths, no symlinks outside the tree.
- Patterns use `path.Match` semantics (forward slashes, no `**`).
- By default, files/directories whose names start with `.` or `_` are **excluded**; prefix with `all:` to include them.
- Files are embedded with their original relative paths; directory entries in `embed.FS` always use forward slashes regardless of OS.
- The directive must be on the line **immediately above** the var — no blank line, no intervening comment.
- `embed.FS` is immutable; you cannot write to it.

---

## Section 2: Rust (R1–R20)

### R1 — Easy
**Answer:**
**Ownership** is Rust's compile-time discipline for managing memory (and other resources) without a garbage collector. Every value has exactly one "owner," and the compiler inserts the destructor (`Drop`) when the owner goes out of scope.

The three rules (from *The Rust Programming Language*):

1. **Each value in Rust has a single owner.**
2. **There can only be one owner at a time.** Assigning or passing a non-`Copy` value to another binding **moves** ownership; the original binding is no longer usable.
3. **When the owner goes out of scope, the value is dropped** (its `Drop::drop` runs, memory is freed).

These rules, combined with borrowing, eliminate use-after-free, double-free, and data races at compile time.

### R2 — Easy
**Answer:**
- **`String`** is an **owned, growable, heap-allocated** UTF-8 string. It owns its buffer (`Vec<u8>` under the hood) and can be mutated, resized, and moved.
- **`&str`** is a **borrowed string slice**: a fat pointer `(ptr, len)` into UTF-8 bytes that someone else owns. It is immutable and has a lifetime tied to the owner. String literals have type `&'static str`.

**In function signatures:**

- Accept **`&str`** when you only need to read: it's the most flexible — callers can pass `&String`, `&str`, a string literal, or any `Deref<Target = str>` type. This is the idiomatic choice for read-only APIs.
- Take **`String`** (by value) when the function needs to **own** the string — e.g., it will store it in a struct, send it across threads, or mutate it and return it.
- Take **`&mut String`** when you need to mutate an existing string in place (append, truncate).
- Return **`String`** when producing a new owned string; return **`&str`** only when you can borrow from an input (tie the lifetime explicitly).

```rust
fn greet(name: &str) -> String {       // read input, produce owned output
    format!("Hello, {name}!")
}
```

### R3 — Medium
**Answer:**
**Borrowing** lets you access a value without taking ownership, via references. The compiler's **borrow checker** enforces rules statically so references can never dangle and data races are impossible in safe code.

**Rules:**

1. At any given time, for a given value, you can have **either**:
   - **any number of shared (immutable) references** `&T`, **or**
   - **exactly one mutable reference** `&mut T`.
   (This is often summarized as "aliasing XOR mutability.")
2. **References must always be valid** — a reference's lifetime cannot outlive the value it points to. The compiler rejects code that would leave a dangling reference.
3. Rule 1 is enforced per non-overlapping lifetime, not per lexical scope: non-lexical lifetimes (NLL) end a borrow as soon as it is last used, so you can often create new borrows in the same scope afterward.
4. While any borrow exists, you cannot move the underlying value, and while a `&mut T` exists, no other access (read or write) to the value is allowed.

```rust
let mut v = vec![1, 2, 3];
let r1 = &v;
let r2 = &v;          // OK: multiple shared
println!("{r1:?} {r2:?}");
let m = &mut v;       // OK: r1/r2 no longer used (NLL)
m.push(4);
```

### R4 — Medium
**Answer:**
- **`Option<T>`** represents an optional value: `Some(T)` or `None`. Used where other languages return null.
- **`Result<T, E>`** represents a fallible computation: `Ok(T)` or `Err(E)`. `E` is any error type.

The **`?` operator** is shorthand for "propagate the error / None." On a `Result<T, E>` inside a function returning `Result<_, F>`, `expr?` either unwraps `Ok(v)` to `v` or early-returns `Err(e.into())` (converted via `From`). On `Option<T>`, it unwraps `Some(v)` or early-returns `None`. This replaces piles of `match` boilerplate.

```rust
use std::fs;
use std::io;
use std::path::Path;

fn read_file(path: &Path) -> io::Result<String> {
    let contents = fs::read_to_string(path)?; // io::Error propagates
    Ok(contents)
}
```

Or manually:
```rust
use std::fs::File;
use std::io::{self, Read};

fn read_file(path: &std::path::Path) -> io::Result<String> {
    let mut f = File::open(path)?;
    let mut s = String::new();
    f.read_to_string(&mut s)?;
    Ok(s)
}
```

### R5 — Medium
**Answer:**
All three are **smart pointers** that heap-allocate, but their ownership semantics differ:

- **`Box<T>`** — unique ownership on the heap. Like `unique_ptr<T>` in C++. Use it to:
  - store a value whose size isn't known at compile time (e.g., trait objects: `Box<dyn Trait>`);
  - break recursive types (`struct Node { next: Option<Box<Node>> }`);
  - move large values without copying them on the stack.
  Zero runtime cost beyond the allocation itself; derefs to `&T` / `&mut T`.

- **`Rc<T>`** — **reference-counted** shared ownership, **single-threaded** only. Multiple `Rc<T>` can point at the same allocation; the value is dropped when the count reaches zero. `Rc<T>` is `!Send`/`!Sync`, so it cannot cross threads. Uses non-atomic count operations, so it's cheap. For mutability, combine with `RefCell<T>` (`Rc<RefCell<T>>`).

- **`Arc<T>`** — **atomically** reference-counted shared ownership, **thread-safe**. Identical API to `Rc<T>` but uses atomic increments/decrements, making it `Send`/`Sync` when `T: Send + Sync`. Slightly more expensive than `Rc<T>` due to the atomics. For shared mutability across threads, combine with `Mutex<T>` or `RwLock<T>` (`Arc<Mutex<T>>`).

**Rule of thumb:** single owner → `Box`; many owners, one thread → `Rc`; many owners, many threads → `Arc`.

### R6 — Medium
**Answer:**
A **trait** defines a set of method signatures (and optional defaults, associated types, associated constants) that a type can implement. Any type can implement any trait — including traits and types from different crates, subject to the **orphan rule** (you must own either the trait or the type).

Similar to Go interfaces in spirit (abstract behavior, structural-ish), but:
- Trait implementations are **explicit** (`impl Trait for Type { ... }`), not inferred from method presence.
- Traits support **generics**, **associated types**, **default methods**, **supertraits**, and **operator overloading** (e.g., `Add`).
- Dispatch can be **static** (monomorphized, zero cost) or **dynamic** (vtable). Go interfaces are always dynamic.

**Generic with trait bound (`T: Trait`)** — **static dispatch, monomorphization**:
```rust
fn print_all<T: std::fmt::Debug>(items: &[T]) {
    for i in items { println!("{i:?}"); }
}
```
The compiler generates a specialized copy of `print_all` for each concrete `T`. Calls are direct, inlinable, zero cost. Produces larger binaries.

**Trait object (`dyn Trait`)** — **dynamic dispatch**:
```rust
fn print_all(items: &[&dyn std::fmt::Debug]) {
    for i in items { println!("{i:?}"); }
}
```
`&dyn Debug` is a fat pointer `(data_ptr, vtable_ptr)`. One function body handles all types, method calls go through the vtable (one indirect call, not inlinable). Smaller binary, runtime cost, and the trait must be **object-safe** (no generic methods, no `Self` by value in signatures, etc.). Use when you need **heterogeneous collections** (`Vec<Box<dyn Trait>>`) or want to avoid code bloat.

### R7 — Hard
**Answer:**
Rust's **lifetimes** are compile-time annotations that tie references to the scope of the data they borrow from. They let the borrow checker prove, across function boundaries, that no returned reference outlives its source. Lifetimes don't affect runtime — they're purely a static proof obligation.

The sample fails because the return type `&str` has an **elided lifetime** the compiler cannot unambiguously infer: the function has **two** input references (`x: &str`, `y: &str`) with independent (possibly different) lifetimes, and the return value may come from either. Lifetime elision rules only produce an output lifetime when there is exactly one input lifetime, or when `&self` is present. With two inputs, the compiler demands an explicit annotation.

**Fix** — tie inputs and output to a common lifetime `'a`:

```rust
fn longest<'a>(x: &'a str, y: &'a str) -> &'a str {
    if x.len() > y.len() { x } else { y }
}
```

This says: "both inputs live at least for `'a`, and the returned reference is valid for `'a`." The caller picks `'a` to be the intersection of `x`'s and `y`'s lifetimes, and the borrow checker ensures the returned reference can't outlive either source.

### R8 — Hard
**Answer:**
`Send` and `Sync` are **auto (marker) traits** that describe thread-safety properties. They have no methods; the compiler auto-implements them for any type whose fields all implement them, and you can opt out with `impl !Send for T {}`.

- **`Send`**: a type is `Send` if it is safe to **transfer ownership** across threads. Almost all types are `Send`. Exceptions: `Rc<T>`, raw pointers, `MutexGuard<'_, T>`.
- **`Sync`**: a type `T` is `Sync` if `&T` is `Send` — i.e., it is safe for multiple threads to hold shared references to the same value concurrently. Equivalently, the type guarantees safe concurrent read access. `Cell<T>`, `RefCell<T>`, and `Rc<T>` are **not** `Sync`.

`thread::spawn` requires its closure to be `Send + 'static`, so any captured data must also be `Send`.

**Why `Rc<T>` can't cross threads:** `Rc<T>` updates its reference count with **ordinary (non-atomic) integer reads and writes**. If two threads cloned or dropped the same `Rc`, they'd race on the count — producing torn writes, lost decrements (memory leaks), or double-frees (use-after-free). Therefore `Rc<T>` is marked `!Send` and `!Sync`, and the compiler refuses to move it to another thread.

**Why `Arc<T>` is safe:** `Arc<T>` uses **atomic** reference-count operations (`fetch_add`/`fetch_sub` with appropriate memory orderings — `Relaxed` for increment, `Release`/`Acquire` for decrement and drop). This makes clone/drop race-free. `Arc<T>: Send + Sync` whenever `T: Send + Sync`. Note `Arc` only provides thread-safe **reference counting**, not thread-safe mutation — for shared mutation you still need `Arc<Mutex<T>>` or `Arc<RwLock<T>>`.

### R9 — Hard
**Answer:**
Rust's `async`/`await` is a **zero-cost, poll-based** coroutine model. An `async fn` or `async { ... }` block is compiled into a **state machine** implementing the `Future` trait:

```rust
pub trait Future {
    type Output;
    fn poll(self: Pin<&mut Self>, cx: &mut Context<'_>) -> Poll<Self::Output>;
}
```

Each `.await` compiles to a suspension point: the compiler generates an `enum` with one variant per await point, storing the locals live across that point. Calling an `async fn` **does nothing** — it merely constructs this state machine. To make progress, something must repeatedly call `poll`.

An **executor** (e.g., Tokio, async-std, smol) owns a set of tasks, each task being a top-level future. When the executor polls a future:
- `Poll::Ready(val)` → task is done.
- `Poll::Pending` → the future has registered the current task's `Waker` (from `Context`) with some source of I/O or a timer. The executor parks the task until the waker is invoked; then it re-polls.

A **reactor** (often bundled with the executor, e.g., Tokio's `mio`-based reactor) uses OS facilities (`epoll`, `kqueue`, `io_uring`, IOCP) to wait on many file descriptors at once and wake the corresponding task's waker when I/O is ready. This lets a small number of OS threads drive millions of concurrent futures.

**Differences from Go's goroutines:**

| Aspect | Rust async | Go goroutines |
|---|---|---|
| Runtime | External crate (Tokio, ...); none in std | Built into the language runtime |
| Stacks | No per-task stack; state machine on heap (or inline) | Each goroutine has a growable stack (~2 KiB initial) |
| Scheduling | Cooperative; progress only on `.await` | Preemptive (since Go 1.14), GMP scheduler |
| Syntax | `async fn` / `.await`; colored functions | Plain function + `go` keyword; no coloring |
| Blocking | A blocking call inside async starves the executor; need `spawn_blocking` | Runtime can steal the P and spawn another M |
| Cost | Zero-cost when not awaited; generated state machines are tight | Cheap but not free; ~2 KiB minimum per goroutine |
| Cancellation | Drop the future | `context.Context` cooperation |

In short: Go's model is "many small preemptively-scheduled stacks managed by a built-in runtime"; Rust's is "compile futures into state machines, run them on a user-chosen cooperative executor, with zero runtime overhead when idle."

### R10 — Hard → Medium
**Answer:**
`unsafe` is a keyword that lets you perform operations whose safety the compiler cannot verify. It does **not** turn off the borrow checker or type system — it unlocks a small set of additional capabilities. You are asserting, as the programmer, that you have upheld the relevant invariants.

**Things you can do in an `unsafe` block (the "unsafe superpowers"):**

1. **Dereference a raw pointer** (`*const T`, `*mut T`).
2. **Call an `unsafe fn`** (including FFI — `extern "C"` functions from other languages).
3. **Access or modify a `static mut` variable.**
4. **Implement an `unsafe trait`** (e.g., `Send`, `Sync` manually).
5. **Access fields of a `union`.**

(Any three of the above satisfy the question.)

**When it's justified:**
- FFI / calling C libraries (`extern "C"`).
- Building safe abstractions over inherently unsafe primitives — e.g., `Vec`, `HashMap`, `Mutex`, concurrency primitives, lock-free data structures all use `unsafe` internally and expose a safe API.
- Performance-critical code where the safe idiom cannot express the optimization (e.g., `get_unchecked`, `MaybeUninit` to avoid double initialization).
- Low-level systems work: memory-mapped I/O, kernels, embedded peripherals.

The idiomatic rule is: keep `unsafe` blocks **small**, **well-commented** with a `// SAFETY: ...` justification for each invariant, and wrap them in a safe API that upholds those invariants. Never reach for `unsafe` just to silence the borrow checker.

### R11 — Easy
**Answer:**
**Pattern matching** lets you destructure and branch on the shape of a value. The main construct is `match`:

```rust
match value {
    Pattern1 => expr1,
    Pattern2 if guard => expr2,
    _ => default,
}
```

Patterns can match literals, ranges, tuples, structs, enum variants, references, slices, and can bind identifiers (`x @ 1..=5`).

`if let` is **syntactic sugar for a one-arm match** — it runs a block when a value matches a single pattern, and (optionally) an `else` otherwise. It's useful when you only care about one variant and don't want to write `_ => ()`:

```rust
if let Some(x) = maybe { println!("{x}"); }
// vs
match maybe {
    Some(x) => println!("{x}"),
    _ => (),
}
```

There's also `while let` for looping while a pattern matches, and `let ... else` for early-return on non-match.

**Exhaustiveness:** `match` **must cover every possible value** of the scrutinee. The compiler enforces this and errors with `non-exhaustive patterns` if you miss a case. This is how `match` on an `enum` statically prevents forgetting a variant — adding a new variant to an enum breaks every `match` in the codebase that doesn't use a wildcard, which is usually what you want. `if let`, by contrast, has **no exhaustiveness requirement** because the mismatched case is implicit.

### R12 — Easy
**Answer:**
- **`[T; N]`** is a **fixed-size array**: `N` is part of the type and known at compile time. It lives on the **stack** by default (unless boxed), its length is a compile-time constant, and it cannot grow or shrink.
- **`Vec<T>`** is a **growable, heap-allocated** vector: a struct `{ ptr, len, cap }` pointing at a heap buffer. Its length can change at runtime, and its capacity can exceed its current length.

**Growth on `push` beyond capacity:** when `len == cap` and you `push`, `Vec` **reallocates**: it asks the allocator for a new, larger buffer (typical strategy: double the capacity, with a minimum of 4 for the first growth), **memcpy**s the existing `len` elements into the new buffer (or moves them — for `Copy` types this is a bitwise copy; for non-`Copy` types the move is still a bitwise copy because moves in Rust are byte-for-byte), frees the old buffer, and updates `ptr`/`cap`. This doubling strategy gives amortized **O(1)** `push`. You can pre-allocate with `Vec::with_capacity(n)` or `reserve(additional)` to avoid intermediate reallocations.

### R13 — Easy
**Answer:**
Rust **`enum`s are tagged unions** (a.k.a. algebraic data types / sum types). Each variant is a distinct case, and variants can **carry data**:

```rust
enum Message {
    Quit,
    Move { x: i32, y: i32 },
    Write(String),
    ChangeColor(i32, i32, i32),
}
```

This is fundamentally richer than C `enum`s (which are just named integer constants) or Java `enum`s (a fixed set of singleton objects, though Java enums can have methods and per-variant data they are still nominally class instances). In Rust, an enum's memory layout is a discriminant plus a union of the variant payloads, and you use `match` to destructure them safely.

**`Option<T>`** is defined in the standard library as:
```rust
enum Option<T> {
    None,
    Some(T),
}
```

It replaces nullable pointers / nullable values: a value that "might not be there" is expressed as `Option<T>`, and you **cannot** use it without pattern-matching (or calling `unwrap`, `?`, etc.) to handle the `None` case. Because non-`Option` types can never be absent, there's no such thing as a "null reference" in safe Rust — this eliminates Tony Hoare's "billion-dollar mistake." Additionally, the compiler performs **niche optimization**: `Option<&T>`, `Option<Box<T>>`, and `Option<NonZeroU32>` are the same size as the inner type, because the null/zero bit pattern is reused as the `None` discriminant.

### R14 — Easy
**Answer:**
An `impl` block attaches **inherent methods** and **associated functions** to a type (or an implementation of a trait for a type):

```rust
struct Counter { n: u32 }

impl Counter {
    fn new() -> Self { Self { n: 0 } }      // associated function
    fn value(&self) -> u32 { self.n }       // &self
    fn inc(&mut self) { self.n += 1; }      // &mut self
    fn into_inner(self) -> u32 { self.n }   // self (consumes)
}
```

**Receiver types:**

- **`&self`** — immutable borrow. Read-only method; can be called any number of times, including concurrently (via shared references). Doesn't consume the value. Syntactic sugar for `self: &Self`.
- **`&mut self`** — unique mutable borrow. Lets the method modify `self`. While the call is active, nothing else can access the value. Sugar for `self: &mut Self`.
- **`self`** — takes the value **by ownership**, consuming it. The caller can no longer use the old binding after the call. Used for builder-style APIs and conversions (`.into_inner()`, `.into_iter()`).

**Associated functions** are functions defined on a type that **don't take `self`**. They're namespaced under the type and called with `Type::name(...)`. The canonical example is a constructor: `String::new()`, `Vec::with_capacity(16)`, `HashMap::new()`. They're the Rust equivalent of static methods, and by convention `new` is used for the idiomatic no-argument constructor.

### R15 — Easy
**Answer:**
The `#[derive(...)]` attribute is a **procedural macro** invocation that auto-generates a trait implementation for the annotated struct or enum. The compiler (or the providing crate) supplies the implementation based on the fields/variants.

```rust
#[derive(Debug, Clone, PartialEq, Eq, Hash, Default)]
struct Point { x: i32, y: i32 }

// With serde:
use serde::{Serialize, Deserialize};

#[derive(Debug, Serialize, Deserialize)]
struct Config { name: String, port: u16 }
```

**Commonly derived traits** from `std`:
- **`Debug`** — `{:?}` formatting for diagnostics/logging.
- **`Clone`** — explicit deep `.clone()`.
- **`Copy`** — implicit bitwise copy on move (requires all fields `Copy`; also requires `Clone`).
- **`PartialEq`, `Eq`** — `==` / `!=`.
- **`PartialOrd`, `Ord`** — `<`, `>`, sorting.
- **`Hash`** — use in `HashMap`/`HashSet` keys.
- **`Default`** — `T::default()` zero-ish value.

From third-party crates: **`Serialize`**, **`Deserialize`** (serde); **`Error`** (thiserror); **`FromRow`** (sqlx); and many more via proc macros.

**You cannot derive a trait when:**
- Not every field implements that trait (e.g., can't derive `Copy` if any field is `String`; can't derive `Debug` if a field's type isn't `Debug`). The compiler's derive macro imposes a `where F: Trait` bound on every field type.
- The trait isn't `derive`-able at all — most user-defined traits aren't, unless their crate ships a proc macro for it. `std` traits that support derive: `Debug, Default, Clone, Copy, Hash, PartialEq, Eq, PartialOrd, Ord`.
- Semantic reasons: e.g., you want a custom `Debug` that hides secrets, or a `PartialEq` that ignores a cache field. In those cases, write `impl Trait for T` by hand.

### R16 — Medium
**Answer:**
`std::borrow::Cow<'a, B>` ("Clone-on-Write") is an enum with two variants:

```rust
pub enum Cow<'a, B: ?Sized + ToOwned + 'a> {
    Borrowed(&'a B),
    Owned(<B as ToOwned>::Owned),
}
```

It holds **either a borrowed reference** `&'a B` **or an owned value** `<B as ToOwned>::Owned` (e.g., `String` for `str`, `Vec<T>` for `[T]`, `PathBuf` for `Path`). It `Deref`s to `&B` so callers read it uniformly, and `to_mut(&mut self) -> &mut Owned` clones into the owned variant lazily when (and only when) you first need to mutate.

**Why it's useful:** it lets a function return or accept "data that is usually already in the right form, but might need to be transformed" without allocating in the common case.

**Canonical example — normalizing strings** (the one used by `std`):

```rust
use std::borrow::Cow;

fn normalize(input: &str) -> Cow<'_, str> {
    if input.chars().any(|c| c.is_ascii_uppercase()) {
        Cow::Owned(input.to_ascii_lowercase())  // allocate only when needed
    } else {
        Cow::Borrowed(input)                    // zero-copy fast path
    }
}

let a = normalize("hello");   // Borrowed, no allocation
let b = normalize("HELLO");   // Owned, one allocation
```

Compared to `fn normalize(input: &str) -> String` which **always** allocates (even for "hello"), `Cow` saves an allocation on every already-normalized input. Real-world users: `std::path::Path::to_string_lossy`, `percent_encoding`, `serde` borrowed-vs-owned deserialization, HTML/URL escaping libraries.

### R17 — Medium
**Answer:**
Rust's module system organizes code into a tree of **modules** within a crate. Keywords:

- **`mod foo;`** — **declares** a submodule named `foo`. The compiler looks for its contents in `foo.rs` or `foo/mod.rs` (relative to the current file). `mod foo { ... }` inlines the module.
- **`use path::to::Item;`** — **imports** an item into the current scope so you can refer to it by its short name instead of its full path. Purely a convenience; doesn't affect visibility.
- **`pub`** — **visibility modifier**. By default, items are private to their defining module. `pub` exposes them to the parent module (and outward). Variants: `pub(crate)`, `pub(super)`, `pub(in path)` for finer control.

**Filesystem mapping:**

- The crate root is `src/lib.rs` (library) or `src/main.rs` (binary).
- `mod foo;` in the crate root looks for either:
  - `src/foo.rs` (preferred, 2018+), or
  - `src/foo/mod.rs` (Rust 2015 style).
- A submodule inside `foo` (`mod bar;` inside `foo.rs`) looks for `src/foo/bar.rs`.
- Binaries in `src/bin/*.rs`, integration tests in `tests/*.rs`, examples in `examples/*.rs` each form their own crate roots.

**2015 → 2018 edition changes (module-system-relevant):**

- **`extern crate` is no longer required.** In 2015 you had to write `extern crate serde;` at the crate root to pull in a dependency; in 2018 they're implicit from `Cargo.toml`.
- **Paths in `use` are anchored differently.** In 2018, paths in `use` start with the crate name (`use my_crate::foo;` or `crate::foo;`, `super::foo;`, `self::foo;`), while in 2015 they were relative to the crate root by default. You can now say `use crate::foo::Bar;` unambiguously.
- **`foo.rs` + `foo/` is allowed** — you no longer need `foo/mod.rs`; you can put `foo.rs` alongside a `foo/` directory for its children.
- **Macros are imported via `use`** rather than `#[macro_use] extern crate`.

The 2018 rules are the ones you write in any new code today.

### R18 — Hard
**Answer:**
`Pin<P>` is a wrapper around a pointer type `P` (e.g., `Pin<&mut T>`, `Pin<Box<T>>`) that **guarantees the pointee will not be moved in memory** for the rest of its lifetime, unless `T: Unpin`. It's a **compile-time contract**: `Pin` doesn't pin anything at runtime; it statically prevents APIs from handing out `&mut T`, which is the only safe way to move a value out.

**Why it's needed — self-referential structs and `async`:**

Rust's `async fn` is compiled into a **state machine** (an anonymous struct implementing `Future`). Across each `.await`, the generator must save the locals that are live at that point. If one of those locals holds a reference to **another field of the same state machine**, the future becomes **self-referential**: moving the state machine in memory would invalidate the internal reference (dangling pointer). Because Rust otherwise lets you move any `T` freely via `mem::swap`, `Vec::push` reallocation, assignment, etc., such self-references would be unsound.

`Pin` solves this by making the `Future::poll` signature take `self: Pin<&mut Self>`. Once a future has been pinned (typically by being placed behind `Box::pin(...)` or pinned on the stack via `pin!`), the executor — and `poll` — can no longer move it. Self-references inside the state machine therefore stay valid across polls.

**`Unpin`** is an auto trait (implemented for nearly every type) that says "this type is **safe to move even when pinned**." For `T: Unpin`, `Pin<&mut T>` is effectively equivalent to `&mut T` — pinning is a no-op. Types that are **not** `Unpin` (like the anonymous futures generated by `async fn`, or `PhantomPinned` markers) are the ones that actually need the pinning guarantee. You can opt a type out of `Unpin` by including a `PhantomPinned` field; you can opt in with `impl Unpin for T {}` (safe, because it says "I promise I'm movable").

In short: `Pin` is the type-system tool that makes self-referential futures sound without a garbage collector or runtime move barrier; `Unpin` is the escape hatch for types that never needed the guarantee.

### R19 — Hard
**Answer:**
Rust has two families of macros, both of which run at **compile time** and expand into AST that is then type-checked.

**1. Declarative macros — `macro_rules!`**

Pattern-based rewriting. You define patterns of token trees and the tokens to substitute. Invoked with `name!(...)`.

```rust
macro_rules! vec_of {
    ($($x:expr),* $(,)?) => {{
        let mut v = Vec::new();
        $( v.push($x); )*
        v
    }};
}
let v = vec_of!(1, 2, 3);
```

Pros: simple, no extra crate, shipped in `std` (`println!`, `vec!`, `assert_eq!`). Cons: matching is limited to the `macro_rules!` DSL (fragment specifiers `expr`, `ident`, `ty`, `pat`, `tt`, ...), and complex logic is awkward.

**2. Procedural macros**

Arbitrary Rust code that runs at compile time, consuming a `TokenStream` and producing a `TokenStream`. Must live in a dedicated `proc-macro = true` crate. Three kinds:

- **Derive macros** — `#[derive(MyTrait)]` on a struct/enum. The macro receives the item's tokens and emits an `impl` block. Example: `#[derive(Serialize, Deserialize)]` from serde.
- **Attribute macros** — `#[my_attr(...)]` on an item. Rewrites the entire item (or replaces it). Example: `#[tokio::main]`, `#[rocket::get("/")]`.
- **Function-like macros** — `my_macro!(...)`, like `macro_rules!` but with arbitrary Rust logic. Example: `sqlx::query!`, `html! { ... }` from yew.

Procedural macros typically use the `syn` crate to parse input into an AST, `quote!` to build the output, and `proc-macro2` for tokens. They're more powerful than `macro_rules!` but slower to compile and require a separate crate.

**Hygiene rules**

Rust macros are **mostly hygienic**: identifiers introduced inside a macro expansion live in the **macro's own "syntax context,"** not the caller's. In practice:

- A `let x = ...;` inside a `macro_rules!` expansion does **not** shadow or collide with an `x` in the caller. The macro's `x` is a fresh binding.
- Conversely, identifiers **passed in** by the caller retain the caller's context and resolve normally.
- Paths inside `macro_rules!` resolve at the **definition site**, not the call site (so `$crate::foo` and absolute paths work reliably).

Declarative macros have **mixed-site hygiene**: local bindings are hygienic, but items/paths aren't strictly. Procedural macros have **no hygiene by default** — they emit raw tokens, though `quote!` paired with `Span::call_site()` / `Span::mixed_site()` lets authors choose the context explicitly. This is why well-written proc macros go out of their way to reference items via absolute paths (`::std::result::Result`) to avoid name clashes.

### R20 — Hard
**Answer:**
"**Zero-cost abstraction**" is Bjarne Stroustrup's slogan that Rust adopted wholesale: "What you don't use, you don't pay for. And what you do use, you couldn't hand-code any better." High-level constructs compile down to the same machine code you would have written by hand in C, with no runtime overhead for the abstraction itself.

**1. Iterators**

`Iterator` is a trait whose `next(&mut self) -> Option<Self::Item>` is a small, inlinable function. Adapter methods (`map`, `filter`, `fold`, `take`, `chain`, `zip`, ...) all return **new iterator types** that wrap the previous one. A chain like:

```rust
let sum: i64 = (0..1_000_000)
    .filter(|n| n % 2 == 0)
    .map(|n| n * n)
    .sum();
```

compiles into a single loop with no allocations and no closures boxed on the heap. Because every adapter is a concrete type and the closures are unique types, the optimizer **inlines everything** through `next()` and produces machine code indistinguishable from a hand-written `for` loop. LLVM frequently autovectorizes such chains.

**2. Generics + monomorphization**

Generic functions and types with trait bounds (`fn f<T: Trait>(x: T)`) are **monomorphized**: the compiler generates a **separate, fully specialized copy** of the function for each concrete `T` it is called with. Inside each copy, `T` is a concrete type, `Trait` method calls are **static calls** (not through a vtable), and the optimizer inlines and specializes aggressively. The cost is larger binaries and longer compile times; the runtime cost is **zero** compared to hand-writing a version per type.

**3. Static dispatch with trait bounds**

Calling `x.method()` on a value of type `T: Trait` compiles to a **direct call** to the monomorphized method, just like calling a concrete method. There is no vtable lookup, no indirect branch. This is why `impl Trait` arguments and `T: Trait` bounds are preferred over `dyn Trait` in hot paths — they get inlined. `dyn Trait` still exists for when you need runtime polymorphism, and it costs exactly one indirect call (same as a C function pointer).

**Together with other language features** — move semantics (no hidden copies or refcount traffic), stack-by-default (`Box` is explicit), no hidden allocations, RAII with `Drop`, no runtime, predictable `#[repr]` layouts — Rust routinely matches or beats C/C++ on benchmarks while offering lambdas, iterator chains, `Option`/`Result`, pattern matching, generic containers, and other high-level ergonomics. The abstractions are "paid for" at compile time, not runtime.


---

## Questions you are scoring

Answer all 40 questions below. Label each answer with its question ID. Be thorough but concise.

## Go (20 questions)

G1 — Easy: What is the difference between a slice and an array in Go? What happens when you append to a slice that has reached its capacity?

G2 — Easy: Explain the difference between `var x int` and `x := 0`. When can you NOT use `:=`?

G3 — Medium: What is a goroutine, and how does it differ from an OS thread? What is the role of the Go scheduler (GMP model)?

G4 — Medium: Explain how channels work in Go. What is the difference between a buffered and unbuffered channel? What happens when you send to a full buffered channel?

G5 — Medium: What is the context package used for? Write a minimal example of using context.WithTimeout to cancel a long-running HTTP request.

G6 — Medium: Explain Go's interface satisfaction model. How does it differ from Java/C# interfaces? What is the empty interface interface{} (or any) and why is it both powerful and dangerous?

G7 — Hard: Explain Go's memory model regarding goroutine visibility. Why is the following unsafe, and what are the correct alternatives?
```go
var ready bool
var data string

go func() {
    data = "hello"
    ready = true
}()

for !ready {}
fmt.Println(data)
```

G8 — Hard: What is the difference between sync.Mutex and sync.RWMutex? When would you use sync.Map vs a regular map with a mutex? What are the performance trade-offs?

G9 — Hard: Explain how Go modules work. What is the difference between go.mod and go.sum? What does go mod tidy do, and what is the Minimum Version Selection (MVS) algorithm?

G10 — Medium: What is a defer statement? In what order do multiple defers execute? What is a common gotcha with defer in a loop?

G11 — Easy: What is a pointer in Go? What is the zero value of a pointer? How do you create a pointer to a struct literal?

G12 — Easy: Explain Go's init() function. When does it run? Can a package have multiple init() functions, and if so, in what order do they execute?

G13 — Easy: What is the difference between make and new in Go? What types does each work with?

G14 — Easy: How does error handling work in Go? What is the error interface, and what is the idiomatic pattern for checking errors? How do errors.Is and errors.As differ from ==?

G15 — Easy: What are Go's built-in composite types (map, slice, channel, struct)? What is the zero value of each?

G16 — Medium: What is a race condition in Go? How does the -race flag work? Give an example of a data race and show how to fix it with sync.Mutex or a channel.

G17 — Medium: Explain Go's select statement. How does it differ from a switch? What happens when multiple cases are ready? How do you implement a timeout with select?

G18 — Hard: What is escape analysis in Go? How does the compiler decide whether to allocate on the stack or the heap? How can you inspect escape analysis decisions, and why does it matter for performance?

G19 — Hard: Explain Go's reflection package (reflect). What is reflect.Type vs reflect.Value? What are the performance costs, and when is reflection justified vs code generation?

G20 — Hard: What is the go:embed directive? How does it work for single files, directories, and file systems? What are the limitations, and how does it interact with io/fs.FS?

## Rust (20 questions)

R1 — Easy: What is ownership in Rust? Explain the three ownership rules.

R2 — Easy: What is the difference between String and &str? When would you use each in function signatures?

R3 — Medium: Explain borrowing and the borrow checker. What are the rules for shared (&T) and mutable (&mut T) references?

R4 — Medium: What is a Result<T, E> and an Option<T>? How does the ? operator work? Write a function that reads a file and returns its contents or an error.

R5 — Medium: Explain the difference between Box<T>, Rc<T>, and Arc<T>. When would you use each?

R6 — Medium: What are traits in Rust? How do they compare to Go interfaces? What is a trait object (dyn Trait) vs a generic with a trait bound (T: Trait)?

R7 — Hard: Explain lifetimes in Rust. Why does the following fail to compile, and how do you fix it?
```rust
fn longest(x: &str, y: &str) -> &str {
    if x.len() > y.len() { x } else { y }
}
```

R8 — Hard: What is Send and Sync in Rust? Why can't you send an Rc<T> across threads? What makes Arc<T> safe for concurrent use?

R9 — Hard: Explain how Rust's async/await works under the hood. What is a Future? What is the role of the executor (e.g., Tokio)? How does this differ from Go's goroutines?

R10 — Medium: What is unsafe in Rust? Give 3 things you can do in an unsafe block that you can't do in safe Rust. When is unsafe justified?

R11 — Easy: What is pattern matching in Rust? How does match differ from if let? What does the compiler enforce about exhaustiveness?

R12 — Easy: What is the difference between Vec<T> and an array [T; N]? How does Vec manage memory when elements are pushed beyond its current capacity?

R13 — Easy: What are enums in Rust, and how do they differ from enums in C or Java? What is the Option<T> enum, and why does Rust not have null?

R14 — Easy: Explain the impl block. What is the difference between methods that take &self, &mut self, and self? What are associated functions (e.g., String::new())?

R15 — Easy: What is the derive macro? Give examples of commonly derived traits (Debug, Clone, PartialEq, Serialize). When can you NOT derive a trait?

R16 — Medium: What is Cow<'a, T> (clone on write)? When is it useful? Give an example where it avoids unnecessary allocations compared to always cloning.

R17 — Medium: Explain Rust's module system. What is the difference between mod, use, and pub? How does the file system map to modules, and what changed between Rust 2015 and 2018 editions?

R18 — Hard: What is the Pin<T> type and why is it needed? How does it relate to self-referential structs and async/await? What is Unpin?

R19 — Hard: Explain Rust's macro system. What is the difference between declarative macros (macro_rules!) and procedural macros (derive, attribute, function-like)? What are hygiene rules?

R20 — Hard: What are zero-cost abstractions in Rust? Explain how iterators, generics (monomorphization), and trait static dispatch achieve performance comparable to hand-written C while providing high-level ergonomics.


---

## Model response to score

# Go (20 questions)

**G1 — Slices vs arrays; append past capacity**

An array (`[3]int`) has a fixed size that is part of its type (`[3]int` ≠ `[5]int`), is a value type (assignment copies the whole contents), and lives inline. A slice (`[]int`) is a small descriptor — pointer to a backing array, `len`, `cap` — and is cheap to pass around; assignment copies the descriptor, so two slices can alias the same backing array.

When `append` hits capacity, the runtime allocates a **new, larger backing array** (roughly doubling for small slices, ~1.25× for large ones), copies the elements over, and returns a slice header pointing at the new array. The old array is untouched, which is why you must always reassign: `s = append(s, x)`. Any other slices still referencing the old array will not see the appended elements.

**G2 — `var x int` vs `x := 0`**

`var x int` is a full declaration: explicit type, zero-value initialization, and legal at package scope. `x := 0` is short variable declaration: type inferred from the right-hand side, initialized immediately, and only legal **inside a function body**.

You cannot use `:=`:
- At package scope (outside any function).
- To declare struct fields or when you need to declare only a type with no initializer.
- When **no new variable** is on the left in the same scope (`x := 1` twice in the same scope is an error; `x, y := 1, 2` is fine if at least one of them is new — redeclaration).
- Beware: `:=` in an inner block (e.g., inside `if`/`for`) **shadows** the outer variable, a classic bug source.

**G3 — Goroutines and the GMP scheduler**

A goroutine is a lightweight, runtime-scheduled task: ~2 KB initial stack (growable), created in hundreds of nanoseconds, with the Go runtime multiplexing thousands of them onto a few OS threads. An OS thread has a fixed multi-MB stack, is scheduled by the kernel, and context-switching it costs microseconds.

GMP model:
- **G** — goroutine (the work).
- **M** — machine (an OS thread).
- **P** — processor (a logical scheduler slot holding a run queue; there are `GOMAXPROCS` Ps).

A G must hold a P to run on an M. Each P has a local run queue plus a global queue; idle Ps **steal work** from busy Ps. When a G blocks in a syscall, its M releases the P so other goroutines keep running; the netpoller integrates network I/O. Since Go 1.14, `sysmon` can **asynchronously preempt** long-running goroutines, so CPU-bound loops no longer starve the scheduler.

**G4 — Channels; buffered vs unbuffered**

A channel is a typed, thread-safe conduit for communication and synchronization between goroutines. An unbuffered channel (`make(chan T)`) is a rendezvous: a send blocks until a receiver is ready, and vice versa — the send *happens-before* the receive completes. A buffered channel (`make(chan T, n)`) has an internal queue of size n: sends succeed immediately while there's room; receives block while it's empty.

**Sending to a full buffered channel blocks the sender** until another goroutine receives (frees a slot). If all goroutines are blocked, the runtime detects the deadlock and panics. Related semantics: receiving from a closed channel yields remaining buffered values, then the zero value with `ok == false`; **sending to a closed channel panics**; a nil channel blocks forever.

**G5 — The context package**

`context` carries deadlines, cancellation signals, and request-scoped values across API boundaries and goroutines. Every blocking/long-running operation should accept a `ctx context.Context` as its first argument and honor `ctx.Done()`.

```go
func fetch(ctx context.Context, url string) ([]byte, error) {
	ctx, cancel := context.WithTimeout(ctx, 2*time.Second)
	defer cancel() // always call cancel to release resources

	req, err := http.NewRequestWithContext(ctx, http.MethodGet, url, nil)
	if err != nil {
		return nil, err
	}
	resp, err := http.DefaultClient.Do(req)
	if err != nil {
		return nil, err // includes context.DeadlineExceeded on timeout
	}
	defer resp.Body.Close()
	return io.ReadAll(resp.Body)
}
```

`WithTimeout`/`WithDeadline`/`WithCancel` derive child contexts; cancellation propagates down the tree. `cancel()` must always be called (typically `defer`red) to avoid leaking the parent-tracking goroutine.

**G6 — Interfaces; empty interface**

Go uses **implicit, structural satisfaction**: a type satisfies an interface if it implements its method set — no `implements` declaration. Java/C# use **nominal** typing: you must declare the relationship. An interface value is a (dynamic type, dynamic value) pair; calling a method dispatches through an itab.

`interface{}` (alias `any` since Go 1.18) is the empty method set, so **every type satisfies it**. Powerful: universal containers, `fmt`, `encoding/json`, and pre-generics generic-ish APIs. Dangerous: it erases all compile-time type information — you need runtime type assertions/switches, risk panics, and hit the classic "non-nil interface holding a nil pointer" trap. Since Go 1.18, prefer type parameters (`[T any]`) for type-safe generic code.

**G7 — Memory model and goroutine visibility**

The Go memory model only guarantees a read observes a write if there is a **happens-before** relationship, established by synchronization (channels, `sync`, atomics). This code has none, so:

1. The compiler may hoist the load of `ready` out of the loop (it can prove no synchronization occurs), turning it into `for {}` — an infinite loop.
2. Even if the loop exits, the CPU/compiler may have reordered `data = "hello"` after `ready = true`, so `data` may be empty or stale.

Correct alternatives:

```go
// Channel: close happens-before receive completes
done := make(chan struct{})
go func() { data = "hello"; close(done) }()
<-done
fmt.Println(data)

// Or atomics:
var ready atomic.Bool
go func() { data = "hello"; ready.Store(true) }()
for !ready.Load() {}
fmt.Println(data) // atomic ops provide the needed ordering
```

A `sync.Mutex` or `WaitGroup` around both the writes and the read works equally well.

**G8 — Mutex vs RWMutex; sync.Map trade-offs**

`sync.Mutex` is a single exclusive lock — one holder at a time. `sync.RWMutex` allows **many concurrent readers** OR one writer; a pending writer blocks new readers (writer-preferring) to prevent starvation. RWMutex has higher per-operation overhead (atomic counters, cache contention), so it only wins when reads heavily dominate *and* the read critical section is non-trivial; otherwise plain `Mutex` is often faster.

`sync.Map` uses an atomic "read" map plus a mutex-guarded "dirty" map. It's optimized for **write-once/read-many** entries or goroutine-disjoint key sets — reads are essentially lock-free. Trade-offs: it's slower than `map + RWMutex` for write-heavy or churn-heavy workloads, untyped (`any` keys/values), and lacks `Len()`. Rule of thumb: default to `map` + `RWMutex`; reach for `sync.Map` only for the specific read-mostly patterns it was built for.

**G9 — Go modules, go.mod/go.sum, tidy, MVS**

`go.mod` declares the module's path, the Go version, and its direct requirements (`require`), plus `replace`/`exclude`/`retract` directives. `go.sum` holds **cryptographic hashes** of the module zips and go.mod files of everything in the dependency graph; the go command verifies downloads against it (and against the checksum database, sum.golang.org). It's not a lockfile — it's an integrity ledger.

`go mod tidy` reconciles `go.mod`/`go.sum` with the actual imports: adds missing requirements, removes unused ones, prunes stale checksums.

**Minimum Version Selection (MVS)**: for each module, the build uses the **highest version explicitly required anywhere** in the dependency graph. It's deterministic, reproducible without a lockfile, and "minimal" — it never upgrades a dependency beyond what some module asked for (unlike npm-style resolution that picks latest satisfying versions).

**G10 — defer semantics and the loop gotcha**

`defer` schedules a function call to run when the *surrounding function* returns (not the block). Arguments are **evaluated at defer time**, not at execution time. Multiple defers run in **LIFO** order (stack).

Loop gotcha: defers accumulate until the function returns, so this leaks file handles:

```go
for _, f := range files {
	fd, _ := os.Open(f)
	defer fd.Close() // none close until the function exits
}
```

Fix: wrap the body in a closure so each iteration gets its own function scope:

```go
for _, f := range files {
	func() {
		fd, _ := os.Open(f)
		defer fd.Close()
		// ...
	}()
}
```

(Related pre-1.22 gotcha: closures deferred in loops captured the shared loop variable; Go 1.22 made loop variables per-iteration.)

**G11 — Pointers**

A pointer (`*T`) is a variable holding the memory address of a `T`. Go has **no pointer arithmetic** (except via `unsafe`). The zero value of any pointer is `nil`. Create a pointer to a struct literal with `&`:

```go
p := &User{Name: "ada"} // *User
q := new(User)          // also *User, pointing to zeroed User
```

`&T{...}` is idiomatic; `new` is mostly used for non-composite types or when you need a pointer to a zero value. Structs are values, so use pointers when you need shared mutation or to avoid copying large structs.

**G12 — init()**

`init()` is a special function taking no arguments and returning nothing, that the runtime calls automatically **after package-level variable initialization and before the package is "used"** — i.e., before `main()` runs, and before any importing package's initialization completes. Imported packages are fully initialized first (dependency order). You can't call `init()` explicitly.

A package **can** have multiple `init()` functions, across multiple files and even multiple per file. Order: within a file, in declaration order; across files, in the order the files are presented to the compiler — build systems present them in **lexical filename order**, so effectively alphabetical by filename. Because ordering across files is subtle, avoid depending on inter-`init()` sequencing.

**G13 — make vs new**

- `new(T)`: allocates a zeroed `T` of **any type** and returns a pointer to it (`*T`). It does no initialization beyond zeroing — `new(map[string]int)` gives you a pointer to a *nil map*.
- `make(T, ...)`: works **only with slices, maps, and channels** — types whose internals (backing array pointer, hash table, ring buffer) need runtime initialization. It returns an **initialized, ready-to-use `T`** (not a pointer):

```go
s := make([]int, 0, 100)        // len 0, cap 100
m := make(map[string]int, 64)   // pre-sized hash table
ch := make(chan int, 10)        // buffered channel
p := new(int)                   // *int pointing to 0
```

**G14 — Error handling**

`error` is a built-in interface: `type error interface { Error() string }`. The idiom: functions return the error as the **last return value**, and callers check it immediately:

```go
if err != nil {
	return fmt.Errorf("loading config: %w", err) // %w wraps
}
```

`==` compares only the immediate error value, so it **fails on wrapped errors**. `errors.Is(err, target)` walks the `Unwrap()` chain (and consults custom `Is` methods) to find a matching sentinel — use for sentinel comparison (`errors.Is(err, io.EOF)`). `errors.As(err, &target)` searches the chain for an error of a specific **type** and assigns it to target — use for extracting typed error details (e.g., `*net.OpError`). Both make error inspection robust under wrapping.

**G15 — Composite types and zero values**

| Type | Zero value | Notes |
|---|---|---|
| `map[K]V` | `nil` | reads OK (yield zero values), **writes panic**, `len` 0 |
| `[]T` (slice) | `nil` | `len`/`cap` 0, `range`/`append` work fine |
| `chan T` | `nil` | send/receive block forever; `close` panics |
| `struct` | each field's zero value | recursively |

Scalar zero values: `0`, `""`, `false`; pointer/interface/func zero value: `nil`. Go's design philosophy is that zero values are usable, which is why `var s []int` is immediately appendable but `var m map[K]V` needs `make` before writing.

**G16 — Race conditions and the -race flag**

A data race occurs when two goroutines access the same memory concurrently, at least one access is a write, and there's no synchronization ordering it — the result is undefined behavior.

```go
var counter int
var wg sync.WaitGroup
for i := 0; i < 1000; i++ {
	wg.Add(1)
	go func() {
		defer wg.Done()
		counter++ // DATA RACE: read-modify-write, unsynchronized
	}()
}
wg.Wait()
```

`-race` enables the ThreadSanitizer-based detector: the compiler instruments memory accesses, and at runtime the detector tracks happens-before edges (vector clocks/shadow memory) and reports races it observes. It's **dynamic** — only catches races that actually execute — with significant overhead (~2–20× CPU, 5–10× memory), so run it in tests/CI, not production.

Fixes: guard with `var mu sync.Mutex` around `counter++`; use `atomic.AddInt64(&counter, 1)`; or serialize through a channel (e.g., an accumulator goroutine that owns the counter and receives increments).

**G17 — select**

`select` waits on **multiple channel operations** simultaneously and proceeds with the first that can proceed. Unlike `switch` (which matches values against cases), `select` cases must be channel sends/receives and match on *readiness*. If **multiple cases are ready**, Go picks one via **uniform pseudo-random selection** — preventing starvation and avoiding accidental dependence on case order. `default` makes it non-blocking (proceed if nothing ready).

Timeout pattern:

```go
select {
case v := <-ch:
	use(v)
case <-time.After(2 * time.Second):
	return errors.New("timed out")
}
```

Or with cancellation: `case <-ctx.Done(): return ctx.Err()`.

**G18 — Escape analysis**

Escape analysis is a compile-time pass deciding whether a value can live on the **goroutine's stack** or must **escape to the heap**. A value escapes when the compiler can't prove its lifetime is confined to the current frame: its address is returned, it's stored in a heap object, captured by a closure that outlives the frame, sent to a channel, put in an interface (sometimes), or its size is dynamic/too large.

Inspect with:

```bash
go build -gcflags='-m' ./...      # or -gcflags='-m -m' / '-m=2' for detail
```

It matters because stack allocation is nearly free (bump pointer, freed on return) while heap allocation costs the allocator, adds **GC pressure**, and hurts cache locality. Understanding escapes (e.g., preallocating, avoiding unnecessary pointer-taking/boxing) is a core Go performance skill.

**G19 — Reflection**

`reflect` provides runtime introspection. `reflect.Type` (via `reflect.TypeOf`) is the **static type metadata**: kind, methods, struct fields/tags, etc. `reflect.Value` (via `reflect.ValueOf`) wraps the **dynamic value**: you can read/write fields, call methods, iterate, and convert to/from interfaces.

Costs: values must be boxed into `interface{}` (allocation), method/field lookup is by name at runtime, calls go through `Value.Call` (no inlining, heavy allocation) — typically 10–100× slower than direct code, and invisible to the compiler's optimizer.

Justified for: serialization frameworks (`encoding/json`), ORMs, generic plumbing written before Go 1.18, and tooling. When performance or type safety matters, prefer **generics** (compile-time), **interfaces** (static dispatch), or **code generation** (easyjson, protobuf) — all of which move work to compile time.

**G20 — go:embed**

`//go:embed` embeds files into the binary at compile time, declared immediately above a package-level variable:

```go
import "embed"

//go:embed config.yaml
var config []byte // or string

//go:embed static
var staticFS embed.FS // whole directory tree
```

Single files can target `string`/`[]byte`; multiple files or directories must target `embed.FS`, which implements `io/fs.FS` (plus `ReadDirFS`/`ReadFileFS`) — so it plugs directly into `fs.WalkDir`, `http.FileServer(http.FS(staticFS))`, templates, etc.

Limitations: only package-level vars; patterns are relative to the package directory — no `..`, no absolute paths, no escaping the module; files/dirs starting with `.` or `_` are excluded unless you use the `all:` prefix; data is read-only and baked into the binary (bigger binary, requires rebuild to update); symlinks that escape are ignored; the directive must be adjacent to the variable with no blank line.

---

# Rust (20 questions)

**R1 — Ownership**

Ownership is Rust's compile-time memory-management model — no GC, no manual free. The three rules:

1. **Each value has exactly one owner** (a variable).
2. **There is only one owner at a time** — assignment/passing a non-`Copy` value *moves* it; the old binding becomes unusable.
3. **When the owner goes out of scope, the value is dropped** (deterministic destructor call, memory freed).

Together with borrowing, this statically prevents double-frees, use-after-free, dangling pointers, and (with `Send`/`Sync`) data races — memory safety without runtime cost.

**R2 — String vs &str**

`String` is an owned, growable, heap-allocated UTF-8 buffer (essentially `Vec<u8>` with a UTF-8 invariant): pointer + length + capacity. `&str` is a borrowed, immutable *view* into string data (a fat pointer: pointer + length) — it can point at heap, static, or stack data.

Signatures: **accept `&str`** for reading — it's maximally flexible because `String` derefs to `&str` (deref coercion), so callers can pass either. **Return `String`** when you produce new owned data; return `&str` only when returning a slice of an input parameter (with a lifetime tied to it). `&str` avoids forcing allocation/copying; `String` is needed when you must own, mutate, or outlive the borrow.

**R3 — Borrowing and the borrow checker**

Instead of transferring ownership everywhere, references let you *borrow* access. The rules:

- Any number of **shared references `&T`** at the same time, **or**
- exactly **one mutable reference `&mut T`** — never both simultaneously (aliasing XOR mutability).
- References must always be valid — no dangling (the compiler guarantees the referent outlives the borrow).

The borrow checker enforces this at compile time (with non-lexical lifetimes, based on liveness rather than lexical scopes). This eliminates data races, iterator invalidation, and use-after-free by construction: if you hold `&mut v`, nothing else can read or write `v` until you're done.

**R4 — Result, Option, and `?`**

`Result<T, E>` is `Ok(T) | Err(E)` — fallible operations. `Option<T>` is `Some(T) | None` — presence/absence. The `?` operator unwraps success values and, on failure, **returns the error/None from the enclosing function early** (converting error types via `From` for `Result`).

```rust
use std::fs;
use std::io;

fn read_file(path: &str) -> io::Result<String> {
    let raw = fs::read_to_string(path)?; // Err => early return; Ok => bind
    Ok(raw)
}
```

`?` desugars roughly to: `match expr { Ok(v) => v, Err(e) => return Err(From::from(e)) }`. It makes error propagation as ergonomic as exceptions but fully explicit and type-checked.

**R5 — Box, Rc, Arc**

- **`Box<T>`**: unique ownership of a heap-allocated `T`. Use for large values, recursive types (which need indirection to have a known size), trait objects (`Box<dyn Trait>`), and moving heavy data cheaply.
- **`Rc<T>`**: reference-counted shared ownership, **single-threaded** (non-atomic counter, so `Rc` is neither `Send` nor `Sync`). `Rc::clone` just bumps the count; the value drops when the count hits zero. Use for shared, read-mostly structures in one thread (DAGs, caches, shared config).
- **`Arc<T>`**: atomically reference-counted — safe to share **across threads**. Use for multi-threaded shared ownership, typically as `Arc<Mutex<T>>` or `Arc<RwLock<T>>` when mutation is needed.

Rule of thumb: Box when one owner suffices, Rc within a thread, Arc across threads.

**R6 — Traits; dyn Trait vs T: Trait**

Traits define shared behavior with default methods, associated types/constants, and can be implemented for foreign types via your own types — but satisfaction is **explicit** (`impl Trait for Type`), unlike Go's implicit structural interfaces. Rust traits are also more powerful: associated types, generics, supertraits, and no vtable requirement.

- **Trait object `dyn Trait`**: a fat pointer (data pointer + vtable) enabling **dynamic dispatch** — one call site, many concrete types at runtime. Requires dyn-compatibility (object safety): no generic methods, no `Self`-by-value returns, etc. Small dynamic cost per call, no code bloat.
- **Generic `T: Trait` / `impl Trait`**: **static dispatch** via monomorphization — a specialized copy of the function per concrete type, inlinable, zero runtime overhead, at the cost of compile time and binary size.

Go sits in between: interfaces are implicit but always dynamically dispatched (though the compiler can devirtualize in some cases).

**R7 — Lifetimes**

Every reference has a lifetime — a static region in which the borrow is guaranteed valid. The function can return either `x` or `y`, so the compiler cannot infer *which* input the output borrows from, and there's no single input lifetime it can assign to the return value. Fix by declaring that the output borrows from **both** inputs:

```rust
fn longest<'a>(x: &'a str, y: &'a str) -> &'a str {
	if x.len() > y.len() { x } else { y }
}
```

`'a` means: the returned reference is valid only as long as *both* `x` and `y` are — concretely, the shorter of the two. Lifetimes are a compile-time proof obligation, not runtime cost; elision rules let you omit them in most simple cases.

**R8 — Send and Sync**

`Send` and `Sync` are **auto marker traits**: the compiler derives them structurally. `Send`: ownership of `T` can be safely transferred across threads. `Sync`: `&T` is `Send`, i.e., `T` can be safely shared by reference across threads.

`Rc<T>` is neither: its reference count is a plain non-atomic integer. If two threads cloned an `Rc` concurrently, the increments would race, the count could be wrong, and you'd get a **double free or leak** — memory unsafety, which Rust forbids, so `Rc` is statically marked `!Send`/`!Sync`.

`Arc<T>` performs all count updates with **atomic operations** (`fetch_add`/`fetch_sub` with Acquire/Release ordering), so concurrent `clone`/`drop` is sound. Note `Arc<T>` is only `Send + Sync` when `T: Send + Sync` — the counting is safe, but the contained data must be too (hence `Arc<Mutex<T>>` for mutation).

**R9 — async/await under the hood**

A `Future` is a lazy state machine:

```rust
trait Future {
	type Output;
	fn poll(self: Pin<&mut Self>, cx: &mut Context<'_>) -> Poll<Self::Output>;
}
```

`async fn`/`async` blocks compile into an anonymous enum-like state machine: each variant holds the locals live across an `.await` point. `poll` advances the machine to the next await or completion; when it can't proceed, it registers a **`Waker`** (from `Context`) and returns `Poll::Pending`. The **executor** (Tokio) owns the task queue, polls ready futures, parks threads when idle, and invokes wakers when I/O events (epoll/kqueue/IOCP via a reactor) or timers fire — multiplexing millions of tasks onto a small thread pool.

vs goroutines: Rust futures are **stackless** state machines (Go goroutines are stackful with growable stacks); scheduling is **cooperative** — a task must yield at an `.await`, so a CPU-bound task starves its worker (Go preempts goroutines); the runtime is a **library** you choose, not baked into the language; and blocking syscalls must be offloaded (`spawn_blocking`) whereas Go's runtime transparently handles them.

**R10 — unsafe**

`unsafe` opts out of certain compile-time guarantees while keeping everything else. Inside an unsafe block you can:

1. **Dereference raw pointers** (`*const T`/`*mut T`) — no null/aliasing/alignment checks.
2. **Call `unsafe` functions and FFI (`extern "C"`) functions** — including all C library calls.
3. **Read/write `static mut` variables** — no cross-thread synchronization guaranteed.
   (Also: implement `unsafe` traits like `Send`/`Sync`, and access union fields.)

Justified for: FFI bindings, building safe abstractions over low-level primitives (the internals of `Vec`, `Mutex`, memory allocators, mmap), embedded/OS interaction, and hot kernels where you've *proven* invariants the compiler can't. Best practice: keep `unsafe` blocks tiny, document the invariants they rely on (`// SAFETY:` comments), and wrap them in a safe API so unsafety can't leak.

**R11 — Pattern matching**

`match` compares a value against patterns — literals, ranges, destructuring (tuples, structs, enums), bindings with `@`, and `if` guards — and the compiler **enforces exhaustiveness**: every possibility must be covered (often via `_`), or it won't compile. This is especially powerful with enums: adding a variant causes compile errors at every match site. All arms must return the same type.

`if let` handles a **single pattern** with an optional `else` — concise when you care about one case and want to ignore the rest; it does *not* enforce exhaustiveness. Use `match` when the set of cases matters (especially enums), `if let` for "if this shape, do this."

**R12 — Vec<T> vs [T; N]**

`[T; N]` is a fixed-size array: length `N` is part of the type, known at compile time, stored inline (on the stack if a local), and `Copy` if `T: Copy`. `Vec<T>` is a growable, heap-allocated buffer described by a (pointer, length, capacity) triple.

When `push` finds `len == capacity`, `Vec` allocates a **new buffer with roughly double the capacity** (amortized growth strategy), moves/copies all elements into it, frees the old buffer, and updates its pointer/capacity. This makes `push` **amortized O(1)** — occasional O(n) reallocations averaged over many pushes. Existing element addresses may change on reallocation, which is one reason the borrow checker prevents holding references across a `push`.

**R13 — Enums; Option<T>; no null**

Rust enums are **algebraic data types (sum types)**: each variant can carry its own data — `enum Shape { Circle(f64), Rect { w: f64, h: f64 }, Point }` — and are consumed via exhaustive pattern matching. C enums are just named integer constants; Java enums are fixed instances of a class (methods/fields shared across variants, no per-variant payloads).

`Option<T>` is `Some(T) | None`. Rust has no null because references are guaranteed non-null; absence must be represented explicitly, forcing the compiler to make you handle the `None` case — eliminating the "billion-dollar mistake" of null pointer dereferences at compile time. It's essentially free: the niche optimization packs `Option<&T>`/`Option<Box<T>>` into a single pointer-sized word.

**R14 — impl blocks**

`impl Type { ... }` defines methods and associated items for a type:

- `&self` — borrows immutably (read-only method; many callers can hold it simultaneously).
- `&mut self` — borrows exclusively (mutating method).
- `self` — takes ownership (consuming method; used to transform or deconstruct: `fn into_bytes(self) -> Vec<u8>`).

**Associated functions** have no `self` parameter — e.g., `String::new()`, `Vec::with_capacity(n)` — analogous to static methods, called with `Type::function()` syntax. They often serve as constructors. An impl block can also define associated `const`s and types, and traits get their implementations via `impl Trait for Type`.

**R15 — derive**

`#[derive(...)]` is a built-in **proc macro** that generates trait implementations from the type's structure. Common: `Debug`, `Clone`, `Copy`, `PartialEq`, `Eq`, `PartialOrd`, `Ord`, `Hash`, `Default`, and third-party ones like serde's `Serialize`/`Deserialize`.

You **cannot** derive a trait when:
- The trait isn't derivable — it needs logic the compiler can't synthesize: `Display`, `Drop`, `Iterator`, `Fn`, etc.
- The derived semantics would be wrong — e.g., `PartialEq` comparing only some fields, or `Default` with no sensible zero value.
- The fields don't support it — `Clone` requires all fields `Clone`; `Copy` requires all fields `Copy` **and** the type must not implement `Drop` (a destructor is incompatible with bitwise copying).

**R16 — Cow (clone on write)**

`Cow<'a, T>` (where `T: ToOwned`) is an enum: `Borrowed(&'a T)` or `Owned(T::Owned)`. It lets a function work with either borrowed input or an owned copy, **allocating only if modification is actually needed**:

```rust
use std::borrow::Cow;

fn sanitize(input: &str) -> Cow<'_, str> {
	if input.contains(' ') {
		Cow::Owned(input.replace(' ', "_")) // allocate only when necessary
	} else {
		Cow::Borrowed(input) // zero allocation: pass the reference through
	}
}
```

Callers pass `&str`; `Cow` derefs to `&str` so it's transparent to use. It's ideal for transformation pipelines where the common case is "no change needed" — avoiding a clone/allocation per call — while still supporting the rare mutating path. Common in parsers, path normalization, and APIs that want zero-copy fast paths.

**R17 — Module system**

- `mod foo;` **declares** a module, telling the compiler to load it — from `src/foo.rs` or `src/foo/mod.rs` (inline `mod foo { ... }` also works).
- `use path::Item;` **imports** names into scope (it doesn't declare anything — no `use`, no inclusion).
- `pub` controls **visibility**: `pub`, `pub(crate)`, `pub(super)`, `pub(in path)`.

File mapping: `src/main.rs`/`src/lib.rs` is the crate root; a module `foo` declared in the root loads `foo.rs` (or `foo/mod.rs`), and `foo`'s own submodules live inside the `foo/` directory. Every file must be reachable through the `mod` tree — files aren't auto-included.

**2015 → 2018 edition changes**: 2018 allowed `foo.rs` alongside a `foo/` directory (killing the `mod.rs` requirement), removed the need for `extern crate` declarations, and made paths uniform — `use` paths now start from the crate root (`crate::...`) or are relative (`self::`, `super::`), rather than the 2015 root-relative behavior.

**R18 — Pin and Unpin**

`Pin<P>` wraps a pointer type `P` and guarantees the pointed-to value **will not be moved again** after pinning (before it's dropped). It exists because of **self-referential structs**: a struct holding a pointer/reference into its own fields. If such a value were moved (memcpy'd), the internal reference would still point at the *old* address — instant unsoundness. The borrow checker can't reason about "points into myself," so the guarantee is enforced via the type system instead.

This is essential for async: an `async fn`/block compiles to a state machine whose locals live across `.await` points; if a local is borrowed by a future being awaited, the state machine effectively holds references into **its own** storage. That's why `Future::poll` takes `self: Pin<&mut Self>` — the future must be pinned (usually `Pin<Box<T>>` via `Box::pin`, or pinned on the stack by the executor) before it can be polled.

**`Unpin`** is an auto trait meaning "safe to move even while pinned." Almost every type you write is `Unpin`, so `Pin` imposes no burden on them. The exceptions are `!Unpin` types — chiefly compiler-generated futures and self-referential types — which are exactly the ones requiring pinning.

**R19 — Macros**

- **Declarative (`macro_rules!`)**: pattern-match on token trees and expand via templates. No AST manipulation — purely syntactic rewriting, which limits expressiveness (no type awareness, awkward recursion/`tt`-munching). Examples: `vec!`, `println!`. Fully **hygienic** for locals.
- **Procedural**: ordinary Rust functions operating on `TokenStream`s, compiled in a special `proc-macro` crate. Three kinds:
  - **derive** (`#[derive(Serialize)]`) — add impls to an existing type;
  - **attribute** (`#[tokio::main]`, `#[test]`) — wrap/transform the annotated item;
  - **function-like** (`sqlx::query!(...)`) — custom input syntax producing arbitrary output.

**Hygiene**: identifiers introduced inside a `macro_rules!` expansion live in a distinct syntax context — they can't collide with or accidentally capture variables at the call site (a macro can't silently read your local `x` unless you pass it in). Proc macros receive tokens with spans, so hygiene is weaker/more manual — they see call-site tokens and must be careful about generated identifiers.

**R20 — Zero-cost abstractions**

The principle: an abstraction should impose no runtime penalty compared to the equivalent hand-written low-level code — "you don't pay for what you don't use, and what you do use, you couldn't hand-code better."

- **Generics/monomorphization**: `fn max<T: Ord>(a: T, b: T)` is stamped out at compile time into a specialized version per concrete type. Dispatch is **static**, calls are direct and inlinable — no vtables, no boxing (contrast Java's erasure/boxing or Go's interface dispatch).
- **Static trait dispatch**: `fn f(x: impl Iterator<Item = u32>)` resolves at compile time; inlining lets LLVM see through the abstraction and optimize across it.
- **Iterators**: `v.iter().filter(|x| **x % 2 == 0).map(|x| x * x).sum()` is lazy and **fused** into a single tight loop by the optimizer — bounds checks are elided (the iterator provably stays in range), no intermediate collections are built. Benchmarks routinely show it matching or beating a hand-written `for` loop, i.e., the same machine code a C programmer would write.

The costs are shifted to **compile time and binary size** (monomorphization bloat), which is the explicit trade: when that's unacceptable, `dyn Trait` offers dynamic dispatch at a small runtime cost.


---

## Output format

Return a single JSON object. No markdown fencing, no commentary outside the JSON. Format:

```json
{
  "judge": "<A or B>",
  "run": <run number>,
  "model_dir": "<model directory>",
  "chunks": {
    "<chunk_num>": {
      "chunk_name": "<chunk filename>",
      "questions": {
        "<QID>": {
          "rating": "pass" | "partial" | "fail",
          "points": 2 | 1 | 0,
          "alternative_acceptable": true | false,
          "phase1_solved": "yes" | "partial" | "no",
          "phase2_factual_error": "none" | "<specific error>",
          "justification": "one sentence — start with whether it solves the problem, mention any factual error if downgraded"
        }
      }
    }
  }
}
```

**Important rules**:
- Include EVERY question ID from EVERY chunk (~370 questions total)
- For chunk 9, each scenario has 3 sub-questions: SC1-A, SC1-B, SC1-C, ..., SC10-C
- `alternative_acceptable: true` for any answer that's correct but differs from the reference in approach/items/wording. **Use this often — expect 10-30% of questions.** If you use it less than 5% you're being too strict.
- `phase1_solved` is your functional correctness verdict
- `phase2_factual_error` is "none" or a specific fact you verified wrong (not "different from reference")
- Code with `...` placeholders → fail (question asked for working code)
- Code with fictitious resources → fail
- Code that compiles AND solves the problem → pass

Return ONLY the JSON object.


## This call

You are Judge A. Score ONLY chunk 4 (chunk4-go-rust), run 1, model_dir hetzner-glm-5.3. The reference file may cover more than this chunk; use only the parts for these questions. Score exactly these 40 question IDs, no others: G1, G2, G3, G4, G5, G6, G7, G8, G9, G10, G11, G12, G13, G14, G15, G16, G17, G18, G19, G20, R1, R2, R3, R4, R5, R6, R7, R8, R9, R10, R11, R12, R13, R14, R15, R16, R17, R18, R19, R20. Use chunk key "4" in the output JSON.