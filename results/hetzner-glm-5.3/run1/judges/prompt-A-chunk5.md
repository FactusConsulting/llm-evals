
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

# .NET + Python Knowledge Test Suite — Answers

---

## Section 1: .NET / C# (DN1–DN20)

### DN1 — Easy
**Answer:**
`class` is a reference type (allocated on the heap, passed by reference, nullable, has identity). `struct` is a value type (allocated inline/on the stack when local, copied by value, non-nullable by default, cannot inherit from other structs/classes but can implement interfaces).

Use a `struct` when:
- The type is small (typically ≤16 bytes).
- It represents a single logical value (coordinates, measurements, identifiers).
- It is immutable.
- It has short lifetime / high allocation churn you want to avoid.
- You want value semantics (e.g. `Point`, `DateTime`, `Guid`).

Avoid structs for large types, mutable data, or types you frequently box. When in doubt, use a `class`.

```csharp
public readonly struct Point(double X, double Y)
{
    public double Distance(Point other)
        => Math.Sqrt(Math.Pow(X - other.X, 2) + Math.Pow(Y - other.Y, 2));
}
```

---

### DN2 — Easy
**Answer:**
- `IEnumerable<T>` represents an in-memory sequence. LINQ operators compile to delegates (`Func<...>`) executed client-side; every `Where`/`Select` iterates the source in .NET.
- `IQueryable<T>` represents a query expression tree. LINQ operators build an `Expression<Func<...>>` that a provider (e.g. EF Core) translates into SQL and executes server-side.

Why it matters for DB queries: if you cast an EF `DbSet<T>` to `IEnumerable<T>` too early (e.g. `.AsEnumerable()` before `.Where`), filtering happens in memory after pulling the entire table. Keep it as `IQueryable<T>` so predicates translate to SQL `WHERE` clauses.

```csharp
// BAD: pulls every user, filters in memory
var users = db.Users.AsEnumerable().Where(u => u.IsActive).ToList();

// GOOD: translates to SELECT ... WHERE IsActive = 1
var users = await db.Users.Where(u => u.IsActive).ToListAsync();
```

---

### DN3 — Medium
**Answer:**
`async`/`await` is compiler sugar over a state machine. `async` methods return a `Task`/`Task<T>`/`ValueTask<T>` and yield control at each `await` point: the compiler rewrites the method into a state machine that captures locals, hooks a continuation onto the awaited task, and returns to the caller. When the awaited operation completes, the continuation resumes (on the captured `SynchronizationContext`/`TaskScheduler` unless `ConfigureAwait(false)`).

- `Task`/`Task<T>`: reference type, cached singletons for trivial completions, always allocates for new work. General-purpose.
- `ValueTask<T>`: struct wrapper over either a synchronously-available result or an `IValueTaskSource<T>`. Avoids heap allocation on hot paths where the method usually completes synchronously (e.g. buffered `Stream.ReadAsync`).

Use `ValueTask<T>` when:
- The method is called on a very hot path.
- It frequently completes synchronously.
- You can guarantee the result is awaited exactly once and not stored/awaited twice.

Otherwise prefer `Task<T>` — it is simpler, cacheable, and composable with `Task.WhenAll`, etc.

```csharp
public async ValueTask<int> ReadAsync(Memory<byte> buf, CancellationToken ct)
{
    if (_buffered.Length > 0) return CopyFromBuffer(buf); // sync path, no alloc
    return await _stream.ReadAsync(buf, ct);
}
```

---

### DN4 — Medium
**Answer:**
Dependency Injection in .NET is built around `IServiceCollection` (registration) and `IServiceProvider` (resolution). You register services in `Program.cs`/`Startup.cs` and the framework constructor-injects them into controllers, middleware, hosted services, etc.

Lifetimes:
- **Transient**: a new instance every time it is requested. Use for lightweight, stateless services.
- **Scoped**: one instance per DI scope. In ASP.NET Core, one per HTTP request. Use for `DbContext`, per-request state.
- **Singleton**: one instance for the whole application lifetime. Use for caches, config, thread-safe stateless helpers.

Common bug — **captive dependency**: injecting a Scoped (or Transient) service into a Singleton. The singleton captures the first scoped instance it ever sees and keeps using it for the entire app lifetime, even after that scope is disposed. This causes `ObjectDisposedException` on the captured `DbContext`, stale data, and thread-safety violations.

Fix: inject `IServiceScopeFactory` (or `IServiceProvider`) into the singleton and create a new scope per unit of work:

```csharp
public sealed class Worker(IServiceScopeFactory scopes) : BackgroundService
{
    protected override async Task ExecuteAsync(CancellationToken ct)
    {
        while (!ct.IsCancellationRequested)
        {
            using var scope = scopes.CreateScope();
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            await DoWorkAsync(db, ct);
        }
    }
}
```

`ValidateScopes = true` (default in Development) catches captive dependencies at startup.

---

### DN5 — Medium
**Answer:**
- `string` is an immutable, heap-allocated, UTF-16 reference type. Every `Substring`, `Trim`, `Split` allocates a new string.
- `ReadOnlySpan<char>` is a stack-only `ref struct` that points into an existing buffer (string, `char[]`, stackalloc) with no allocation. Slicing is a pointer+length adjustment.

Use `Span<T>`/`ReadOnlySpan<T>` for:
- Zero-allocation parsing (`int.Parse(ReadOnlySpan<char>)`, `Utf8Parser`).
- Hot-path string slicing where GC pressure matters.
- Interop with `stackalloc` buffers or native memory.

Constraints: `Span<T>` cannot be stored on the heap, in async state machines, in iterators, as a field of a normal class, or captured by lambdas. For those cases use `Memory<T>`/`ReadOnlyMemory<T>`.

```csharp
static int SumCsv(ReadOnlySpan<char> input)
{
    int total = 0;
    foreach (var range in input.Split(','))
        total += int.Parse(input[range]);
    return total;
}
```

---

### DN6 — Medium
**Answer:**
The .NET GC is a **generational, tracing, compacting** garbage collector. It groups objects by age:

- **Gen 0**: newly allocated small objects. Collected most frequently, very cheap.
- **Gen 1**: survivors of one Gen 0 collection. Acts as a buffer between short- and long-lived objects.
- **Gen 2**: long-lived objects. Full collection — most expensive.
- **Large Object Heap (LOH)**: objects ≥85,000 bytes. Allocated directly in Gen 2, historically not compacted (compaction is opt-in via `GCSettings.LargeObjectHeapCompactionMode`). Causes fragmentation if churned.
- **POH (Pinned Object Heap)**: .NET 5+, for long-lived pinned buffers.

The GC marks roots (stack, statics, GC handles), traces reachable objects, sweeps the rest, and compacts survivors (except historically LOH).

**`IDisposable`** exists because the GC only manages *managed memory*. Unmanaged resources — file handles, sockets, DB connections, native memory, OS handles — are not tracked by the GC and must be released deterministically. `IDisposable.Dispose()` (usually via `using`) releases them immediately. Finalizers (`~Foo()`) are a safety net but non-deterministic and expensive. The canonical pattern:

```csharp
public sealed class Resource : IDisposable
{
    private SafeFileHandle? _handle;
    public void Dispose()
    {
        _handle?.Dispose();
        _handle = null;
    }
}
```

---

### DN7 — Hard
**Answer:**
`await task` by default captures the current `SynchronizationContext` (or `TaskScheduler.Current` if none) and posts the continuation back to it. `ConfigureAwait(false)` tells the awaiter: "don't bother, resume on any thread-pool thread."

`SynchronizationContext` is the abstraction that lets WinForms/WPF/older ASP.NET marshal continuations back to the UI thread / request thread.

**Use `ConfigureAwait(false)`:**
- In **library code** where you don't know the caller's context. Avoids forcing callers onto a single context and prevents UI deadlocks when the caller blocks with `.Result` / `.Wait()`.
- In any code path that doesn't touch UI controls or request-bound state.

**Don't use it:**
- In **UI event handlers** that need to update controls after `await` (WinForms/WPF/MAUI) — you need the UI context back.
- In **ASP.NET Core** app code (controllers, middleware) — there is no `SynchronizationContext`, so `ConfigureAwait(false)` is a no-op. It's neither harmful nor helpful in app code; most teams skip it in ASP.NET Core and keep it only in shared libraries.

The classic deadlock: UI thread calls `someTask.Result`, the task's continuation tries to post back to the (blocked) UI thread → deadlock. `ConfigureAwait(false)` inside the library breaks the cycle.

```csharp
// Library code
public async Task<string> FetchAsync(Uri uri)
{
    using var resp = await _http.GetAsync(uri).ConfigureAwait(false);
    return await resp.Content.ReadAsStringAsync().ConfigureAwait(false);
}
```

---

### DN8 — Hard
**Answer:**
- **Primary constructors (C# 12)**: parameters declared on the type header are in scope for the entire type body, replacing boilerplate field init. Works on `class`, `struct`, `record`.
- **Collection expressions (C# 12)**: `[1, 2, 3]` target-typed literal that works with arrays, `List<T>`, `Span<T>`, `ImmutableArray<T>`, any type with a `[CollectionBuilder]` attribute. Supports spreads: `[..a, ..b, 42]`.
- **FrozenDictionary / FrozenSet (.NET 8)**: immutable, read-optimized collections in `System.Collections.Frozen`. Built once via `ToFrozenDictionary()`, then lookups are significantly faster than `Dictionary<TKey,TValue>`. Use for config/lookup tables computed at startup.

Minimal primary constructor + DI example:

```csharp
using Microsoft.Extensions.Logging;

public sealed class OrderService(
    IOrderRepository repo,
    ILogger<OrderService> logger)
{
    public async Task<Order> PlaceAsync(OrderRequest req, CancellationToken ct)
    {
        logger.LogInformation("Placing order for {Customer}", req.CustomerId);
        var order = new Order(req.CustomerId, [.. req.Items]); // collection expr
        await repo.SaveAsync(order, ct);
        return order;
    }
}

// Program.cs
builder.Services.AddScoped<IOrderRepository, SqlOrderRepository>();
builder.Services.AddScoped<OrderService>();
```

---

### DN9 — Hard
**Answer:**
Symptoms — `ObjectDisposedException: Cannot access a disposed object. Object name: 'AppDbContext'` under concurrent load.

**Most likely cause**: a captive / shared `DbContext`. `DbContext` is **not thread-safe** and is registered as **Scoped** (one per HTTP request) by `AddDbContext`. Common ways the bug manifests:

1. A singleton service (cache, background hosted service, static) captures the `DbContext` from the first request and reuses it after that scope is disposed.
2. Controller code does `Task.WhenAll(db.X.ToListAsync(), db.Y.ToListAsync())` — two concurrent operations on the *same* context. Under load the second call can hit a disposed connection / race the first.
3. Fire-and-forget `Task.Run(() => db.SaveChangesAsync())` after the request has ended → the scope is already gone.
4. Storing `DbContext` in a static field or an `IMemoryCache` entry.

**Fix**: obey scoping. For background work, inject `IDbContextFactory<T>` (registered with `AddDbContextFactory`) or `IServiceScopeFactory` and create a fresh context per operation:

```csharp
// Startup
builder.Services.AddDbContextFactory<AppDbContext>(o =>
    o.UseNpgsql(cfg.GetConnectionString("Db")));

// Background worker
public sealed class Importer(IDbContextFactory<AppDbContext> factory) : BackgroundService
{
    protected override async Task ExecuteAsync(CancellationToken ct)
    {
        await using var db = await factory.CreateDbContextAsync(ct);
        await db.Imports.AddAsync(new Import(), ct);
        await db.SaveChangesAsync(ct);
    }
}
```

Never await two `DbContext` operations in parallel on the same instance; sequence them or use separate contexts. Enable `ServiceProviderOptions.ValidateScopes = true` to catch captive deps at startup.

---

### DN10 — Medium
**Answer:**
- **`class`**: reference type, reference equality by default, mutable, no built-in value semantics.
- **`record` (class)** (C# 9): reference type with compiler-generated value-based `Equals`/`GetHashCode`, `ToString`, `Deconstruct`, and a `with` expression for non-destructive mutation. Primary constructor defines init-only positional properties.
- **`record struct`** (C# 10): value type + the same record niceties (value equality, `with`, etc). Mutable by default; add `readonly` to make immutable.
- **`struct`**: value type, default equality is field-wise but via reflection (slow) unless you override it.

Choose:
- `class` — most OO services, entities with identity, things with behavior and mutable state.
- `record` — immutable DTOs, value-like reference types (events, messages, API contracts).
- `record struct` — small immutable values where you also want equality/`with` without heap allocation (e.g. `Money`, `Coordinate`).
- `struct` — small values where you manage equality manually or use `record struct`.

```csharp
public record Person(string First, string Last);
public readonly record struct Money(decimal Amount, string Currency);
```

---

### DN11 — Easy
**Answer:**
All three pass by reference, but with different initialization/assignment rules:

- **`ref`**: variable must be assigned before the call; the callee can read and write it.
- **`out`**: variable need not be assigned before the call; the callee *must* assign it before returning. Used for multiple return values (e.g. `int.TryParse(s, out int n)`).
- **`in`**: pass by readonly reference. Callee can read but not modify. Used to avoid copying large structs while preserving immutability.

```csharp
void Swap(ref int a, ref int b) { (a, b) = (b, a); }
bool TryGet(string key, out string value) { value = "hi"; return true; }
double Length(in Vector3 v) => Math.Sqrt(v.X*v.X + v.Y*v.Y + v.Z*v.Z);
```

---

### DN12 — Easy
**Answer:**
**Nullable reference types (NRT)** — enabled with `#nullable enable` or `<Nullable>enable</Nullable>` in the csproj — turn the `?` suffix on reference types into a compile-time *annotation*. The compiler performs flow analysis and warns when you dereference a possibly-null value or assign `null` to a non-nullable reference. **At runtime, a `string?` is still just a `string`** — the type is identical; only the metadata and warnings change.

**Nullable value types** (`int?`, i.e. `Nullable<int>`) are a completely different feature: a real struct wrapper (`Nullable<T>`) with a `HasValue` flag and `Value` payload. It changes the runtime type and boxing behavior.

```csharp
#nullable enable
string?  maybeName = null;   // compile-time annotation only
int?     maybeAge  = null;   // actual Nullable<int> struct

if (maybeName is not null) Console.WriteLine(maybeName.Length); // no warning
```

---

### DN13 — Easy
**Answer:**
**LINQ** (Language-Integrated Query) is a set of standard query operators (`Where`, `Select`, `GroupBy`, `Join`, `OrderBy`, …) that work on `IEnumerable<T>` and `IQueryable<T>`, plus C# language syntax for expressing queries.

- **Method syntax**: fluent calls — `list.Where(x => x > 3).Select(x => x * x)`.
- **Query syntax**: SQL-like keywords — `from x in list where x > 3 select x * x`. The compiler rewrites it into method-syntax calls, so they are equivalent. Query syntax is often clearer for multi-`from`/`join`/`group`.

**Deferred execution**: LINQ operators that return `IEnumerable<T>`/`IQueryable<T>` do *not* execute when you call them; they build a pipeline that runs only when enumerated (`foreach`, `ToList`, `ToArray`, `First`, `Count`, etc.). This lets you compose queries cheaply and means the source is re-evaluated each time you enumerate.

```csharp
var q = numbers.Where(n => { Console.WriteLine(n); return n > 2; });
// nothing printed yet
foreach (var _ in q) { }     // prints now
foreach (var _ in q) { }     // prints AGAIN
```

---

### DN14 — Easy
**Answer:**
Generic constraints restrict what a type parameter `T` can be, enabling operations on it in the generic code.

- `where T : class` — `T` must be a reference type (nullable reference if `T : class?`).
- `where T : struct` — `T` must be a non-nullable value type.
- `where T : new()` — `T` must have a public parameterless constructor (lets you do `new T()`).
- `where T : IComparable<T>` — `T` must implement `IComparable<T>` (lets you call `a.CompareTo(b)`).

Other useful ones: `where T : SomeBaseClass`, `where T : unmanaged`, `where T : notnull`, `where T : U` (another type parameter).

Combine them when you need multiple capabilities — class constraint first, then interfaces, then `new()` last:

```csharp
public T CreateSorted<T>() where T : class, IComparable<T>, new()
{
    var t = new T();
    // ... use CompareTo, treat as reference type ...
    return t;
}
```

---

### DN15 — Easy
**Answer:**
- **`abstract class`**: can have state (fields), constructors, mix of abstract and concrete members, access modifiers on members, and a class can only inherit one. Models an "is-a" relationship with shared implementation.
- **`interface`**: historically pure contract — no fields/state, no constructors, all members public, a class can implement many. Models a capability ("can do").

**C# 8 default interface methods (DIMs)** let an interface provide a default implementation for a method, so you can add new members to an existing interface without breaking implementers. That blurred the line, but differences remain:

- Interfaces still cannot hold instance fields/state. (Static fields and static abstracts from C# 11 are allowed.)
- Interfaces still support multiple inheritance; abstract classes do not.
- Default interface members are resolved differently (they aren't virtual via the class's vtable by default; you call them through the interface).

Rule of thumb: use an abstract class when you need shared state/implementation; use an interface to define a capability or to enable multiple inheritance of behavior.

---

### DN16 — Medium
**Answer:**
ASP.NET Core processes each request through a **middleware pipeline** — an ordered chain of delegates where each can inspect/modify the request, call `next`, then inspect/modify the response. It's built in `Program.cs` via `WebApplication`/`IApplicationBuilder`.

- `app.Use(async (ctx, next) => { /* before */ await next(); /* after */ })` — adds middleware that can call (or short-circuit) the next component.
- `app.Map("/admin", adminApp => { ... })` — branches the pipeline based on the request path prefix.
- `app.Run(async ctx => { ... })` — terminal middleware that does not call `next`; ends the pipeline.

**Ordering matters** — middleware runs top-to-bottom on the request side and bottom-to-top on the response side. The canonical order is: ExceptionHandler → HSTS → HttpsRedirection → StaticFiles → Routing → CORS → Authentication → Authorization → EndpointMiddleware. Putting `UseAuthorization` before `UseAuthentication`, or routing after endpoints, breaks things.

**Exception handling** middleware (`app.UseExceptionHandler("/error")` or `app.UseDeveloperExceptionPage()`) must be registered *first* so it wraps everything downstream. When a later middleware throws, control unwinds to the exception handler, which re-executes the pipeline for the error path (or produces a ProblemDetails response).

```csharp
var app = builder.Build();

app.UseExceptionHandler("/error");
app.UseHttpsRedirection();
app.UseStaticFiles();
app.UseRouting();
app.UseAuthentication();
app.UseAuthorization();
app.MapControllers();
app.Run();
```

---

### DN17 — Medium
**Answer:**
`System.Threading.Channels.Channel<T>` is a high-performance, **async-friendly**, lock-free producer/consumer queue. A `Channel<T>` exposes a `ChannelWriter<T>` and `ChannelReader<T>`; readers/writers `await` on empty/full state instead of blocking.

Comparison to `BlockingCollection<T>`:

| | `Channel<T>` | `BlockingCollection<T>` |
|---|---|---|
| API | Async (`WriteAsync`, `ReadAsync`, `WaitToReadAsync`) | Blocking (`Take`, `Add`) |
| Backpressure | Bounded channels `await` when full | Blocks thread when full |
| Allocation | Low, optimized for async | Higher, thread-blocking |
| Use case | Modern async pipelines | Legacy thread-based producer/consumer |

Prefer `Channel<T>` in new async code; `BlockingCollection<T>` when you're stuck with synchronous thread-per-worker code.

Bounded channel with backpressure:

```csharp
var channel = Channel.CreateBounded<WorkItem>(new BoundedChannelOptions(100)
{
    FullMode = BoundedChannelFullMode.Wait,
    SingleReader = false,
    SingleWriter = false,
});

// Producer
_ = Task.Run(async () =>
{
    foreach (var item in Source())
        await channel.Writer.WriteAsync(item); // awaits when queue full
    channel.Writer.Complete();
});

// Consumer
await foreach (var item in channel.Reader.ReadAllAsync())
    await ProcessAsync(item);
```

---

### DN18 — Hard
**Answer:**
**Source Generators** are Roslyn components that run during compilation, inspect the compilation's syntax trees and semantic model, and *emit additional C# source files* that are compiled alongside your code. Output is plain C#; nothing is injected post-compile.

- **vs. reflection**: reflection is runtime, pays a startup and per-call cost, can't be trimmed or AOT-compiled well, and can't be statically verified. Source generators do the work at build time → zero runtime reflection cost, trim/AOT friendly, easy to debug as real code.
- **vs. IL weaving** (Fody, PostSharp): IL weaving mutates already-compiled IL, which is harder to debug, can break analyzers/tooling, and is not Roslyn-native. Source generators only *add* code and integrate with incremental builds, IDE, and NuGet cleanly.

**`ISourceGenerator`** (original API) runs every time anything in the compilation changes — bad for IDE performance on large solutions.

**`IIncrementalGenerator`** (the preferred API since .NET 6/C# 10) models the generator as a pipeline of `IncrementalValueProvider<T>` transforms. Roslyn caches the output of each stage keyed on input equality, so unchanged inputs short-circuit. The result is vastly better IDE responsiveness and incremental build times. It's now the only recommended shape; `ISourceGenerator` is effectively legacy.

Examples in the wild: `System.Text.Json` source generator, `LoggerMessage` generator, `Regex` generator, `GeneratedComInterface`.

---

### DN19 — Hard
**Answer:**
**TPL Dataflow** (`System.Threading.Tasks.Dataflow`) is a library of composable blocks for in-process message-passing pipelines. Each block has an input buffer, optional processing, and an output buffer; you `LinkTo` blocks to form a graph.

Key blocks:
- **`ActionBlock<T>`**: terminal. Accepts items and runs an `Action`/`Func<T, Task>` on each. Supports `MaxDegreeOfParallelism`, `BoundedCapacity`, async delegates.
- **`TransformBlock<TIn, TOut>`**: accepts `TIn`, produces `TOut`. Core of a pipeline stage.
- **`TransformManyBlock<TIn, TOut>`**: produces zero-or-many outputs per input (fan-out).
- **`BufferBlock<T>`**: pure FIFO queue with no processing. Useful as a fan-in/fan-out point or decoupling buffer.
- **`BroadcastBlock<T>`**: keeps only the latest item, broadcasts to all linked targets.
- **`BatchBlock<T>`**: groups N items into `T[]`.

Comparison to `System.Threading.Channels`:

| | TPL Dataflow | Channels |
|---|---|---|
| Abstraction | High-level pipeline graph | Low-level async queue |
| Parallelism | Built-in (`MaxDegreeOfParallelism`) | You write the loop |
| Backpressure | `BoundedCapacity` | `CreateBounded` |
| Overhead | Heavier, more allocations | Very light |
| Async-first | Partial (delegates can be async) | Fully async |
| Use case | Complex ETL-style graphs, fan-in/out | Simple high-throughput async producer/consumer |

Channels are usually the better choice for new code unless you specifically need Dataflow's graph wiring and built-in parallelism knobs.

```csharp
var download = new TransformBlock<string, byte[]>(
    async url => await http.GetByteArrayAsync(url),
    new ExecutionDataflowBlockOptions { MaxDegreeOfParallelism = 4, BoundedCapacity = 16 });

var save = new ActionBlock<byte[]>(
    bytes => File.WriteAllBytesAsync(Path.GetTempFileName(), bytes),
    new ExecutionDataflowBlockOptions { BoundedCapacity = 16 });

download.LinkTo(save, new DataflowLinkOptions { PropagateCompletion = true });
```

---

### DN20 — Hard
**Answer:**
**Minimal APIs** (.NET 6+) are a lightweight way to build HTTP endpoints without MVC controllers. You register routes directly on `WebApplication`:

```csharp
var app = builder.Build();
app.MapGet("/users/{id:int}", async (int id, AppDb db) => await db.Users.FindAsync(id) is {} u ? Results.Ok(u) : Results.NotFound());
app.Run();
```

Differences from controllers:
- No `Controller` base class, no action filters, no model binding attributes (though most attributes like `[FromBody]`, `[FromServices]` still work).
- Binding is inferred from parameter type (route/query/services/body).
- Less ceremony; great for microservices and small APIs.

**Trade-offs:**
- *Testability*: controller actions are just methods, easy to unit-test in isolation; minimal APIs tied to lambdas are harder to unit-test directly (people extract handlers into named methods or classes, use `WebApplicationFactory` integration tests).
- *Middleware*: identical — minimal APIs run in the same ASP.NET Core pipeline.
- *OpenAPI*: supported via `Microsoft.AspNetCore.OpenApi`/Swashbuckle + `.WithOpenApi()`, `.Produces<T>()`, `.WithName()`, etc. Controllers get richer metadata for free via attributes; minimal APIs need more explicit calls but parity has improved a lot in .NET 7/8/9.
- *Features like model validation, filters, versioning*: historically controller territory; endpoint filters and route groups close most of the gap.

**Route groups** (`MapGroup`) let you share a path prefix, filters, metadata, and auth across a set of endpoints:

```csharp
var users = app.MapGroup("/users").RequireAuthorization().WithTags("Users");
users.MapGet("/{id:int}", GetUser);
users.MapPost("/", CreateUser);
```

**Endpoint filters** (`AddEndpointFilter`) are the minimal-API analogue of action filters. They run per-endpoint around the handler and can short-circuit or transform the result:

```csharp
app.MapPost("/orders", CreateOrder)
   .AddEndpointFilter(async (ctx, next) =>
   {
       if (ctx.HttpContext.User.Identity?.IsAuthenticated != true)
           return Results.Unauthorized();
       return await next(ctx);
   });
```

Use minimal APIs for small/microservices and internal tools; use controllers when you need the full MVC feature set (complex model validation, OData, conventions) or a larger team already standardized on them.

---

## Section 2: Python (P1–P20)

### P1 — Easy
**Answer:**
- **`list`**: mutable, ordered sequence. Supports append/insert/remove. `[1, 2, 3]`.
- **`tuple`**: immutable, ordered sequence. Hashable if all elements are hashable, so can be used as dict keys / set members. Slightly less memory and faster to iterate. `(1, 2, 3)`.
- **`set`**: mutable, unordered collection of unique hashable elements. Supports O(1) membership and set algebra (`|`, `&`, `-`, `^`). `{1, 2, 3}`.
- **`frozenset`**: immutable, hashable version of `set`. Can be used as dict key / set member. `frozenset({1, 2, 3})`.

Rule of thumb: use a `tuple` for fixed records / hashable composites, a `list` for mutable sequences, a `set` for dedup/membership, and a `frozenset` when you need a set you can hash.

---

### P2 — Easy
**Answer:**
The **GIL** is a mutex in CPython that ensures only one thread executes Python bytecode at a time. It exists to make reference counting and C-extension state simple and safe.

- **CPU-bound pure-Python workloads** are serialized — adding threads gives no speedup, sometimes a slowdown.
- **I/O-bound workloads** (network, disk, subprocess) are *not* hurt because the GIL is released around blocking I/O calls and around long-running C code (numpy, zlib, hashlib, ...). Threads are fine here.

Workarounds:
- **`multiprocessing`** / `concurrent.futures.ProcessPoolExecutor`: separate processes, each with its own interpreter and GIL. True parallelism, but IPC costs (pickling).
- **C extensions** that release the GIL (numpy, pandas, PyTorch, polars, numba).
- **`asyncio`** for I/O concurrency without threads.
- **PEP 703 / free-threaded CPython**: experimental in 3.13, officially supported from 3.14 (PEP 779); a separate `--disable-gil` build (`python3.14t`), still optional.
- **Subinterpreters per PEP 684** (3.12+): each interpreter has its own GIL.

---

### P3 — Medium
**Answer:**
- `copy.copy(x)` — **shallow copy**. Creates a new outer container but copies *references* to the inner objects.
- `copy.deepcopy(x)` — **deep copy**. Recursively copies every nested object, handling cycles via a memo dict.

Shallow copy bites when you mutate a nested mutable:

```python
import copy

original = [[1, 2], [3, 4]]
shallow  = copy.copy(original)
shallow[0].append(99)

print(original)   # [[1, 2, 99], [3, 4]]  <-- also mutated!
print(shallow)    # [[1, 2, 99], [3, 4]]

deep = copy.deepcopy(original)
deep[0].append(42)
print(original)   # unchanged
```

Use `deepcopy` when you need true isolation; note it is slow and can break on objects with non-picklable state unless they implement `__deepcopy__`.

---

### P4 — Medium
**Answer:**
A **decorator** is a callable that takes a function and returns a (usually wrapped) function. Python's `@decorator` syntax is sugar for `f = decorator(f)`. Use `functools.wraps` to preserve the wrapped function's `__name__`, `__doc__`, and signature.

```python
import functools
import logging
import time
from typing import Callable, ParamSpec, TypeVar

P = ParamSpec("P")
R = TypeVar("R")
log = logging.getLogger(__name__)

def timed(func: Callable[P, R]) -> Callable[P, R]:
    @functools.wraps(func)
    def wrapper(*args: P.args, **kwargs: P.kwargs) -> R:
        start = time.perf_counter()
        try:
            return func(*args, **kwargs)
        finally:
            elapsed = time.perf_counter() - start
            log.info("%s took %.3f ms", func.__qualname__, elapsed * 1000)
    return wrapper

@timed
def slow_add(a: int, b: int) -> int:
    time.sleep(0.1)
    return a + b
```

---

### P5 — Medium
**Answer:**
A **generator** is a function containing `yield`. Calling it returns a generator object — an iterator that runs the body lazily, pausing at each `yield` and resuming on the next `next()`/`for` step.

Differences from returning a list:
- **Memory**: only one item materialized at a time — can iterate infinite or huge streams.
- **Laziness**: work is done on demand, enabling pipelines and early termination.
- **Single-pass**: generators are exhausted after one iteration; lists can be iterated repeatedly.
- **Indexing/length**: generators don't support `len()` or random access.

`yield from iterable` delegates iteration (and `.send()`/`.throw()`/`.return`) to a sub-iterator. It's shorthand for `for x in iterable: yield x`, but also forwards values and exceptions properly — essential for composing generators.

```python
def flatten(nested):
    for item in nested:
        if isinstance(item, list):
            yield from flatten(item)
        else:
            yield item

list(flatten([1, [2, [3, 4], 5], 6]))  # [1, 2, 3, 4, 5, 6]
```

---

### P6 — Medium
**Answer:**
`asyncio` runs coroutines on a single-threaded **event loop** that multiplexes I/O via `selectors`. When a coroutine `await`s a future, the loop suspends it and resumes another ready task.

- **`asyncio.run(coro)`** — top-level entry point. Creates a new event loop, runs the coroutine to completion, closes the loop. Call it *once* from synchronous code.
- **`asyncio.create_task(coro)`** — schedules a coroutine to run concurrently on the current loop and returns a `Task`. The task starts executing at the next await point. Must be awaited (or the result retrieved) — orphan tasks are a common bug; keep a strong reference.
- **`asyncio.gather(*aws)`** — schedules multiple awaitables concurrently and awaits them all, returning their results as a list (or raising the first exception, unless `return_exceptions=True`). In 3.11+, `asyncio.TaskGroup` is the preferred structured-concurrency alternative.

`time.sleep(n)` **blocks the OS thread** — since the event loop *is* that thread, every other task is frozen for `n` seconds. Use `await asyncio.sleep(n)` instead, which yields to the loop. Same rule applies to any blocking call (`requests.get`, DB drivers without async support) — wrap them in `asyncio.to_thread(fn, ...)` or use an async-native library.

```python
import asyncio

async def fetch(name, delay):
    await asyncio.sleep(delay)
    return name

async def main():
    results = await asyncio.gather(fetch("a", 1), fetch("b", 2))
    print(results)

asyncio.run(main())
```

---

### P7 — Hard
**Answer:**
Python's **Method Resolution Order** determines the order in which base classes are searched for an attribute. Python 3 uses the **C3 linearization** algorithm, which guarantees:

1. Subclasses appear before their bases.
2. The order of bases in the class definition is preserved.
3. Monotonicity — a parent's MRO is preserved in children.

You can inspect it via `Cls.__mro__` or `Cls.mro()`.

For the example:

```python
class A:
    def who(self): return "A"
class B(A):
    pass
class C(A):
    def who(self): return "C"
class D(B, C):
    pass
print(D().who())
```

`D.__mro__` is `(D, B, C, A, object)`. Attribute lookup for `who` walks this list:
1. `D` — not defined.
2. `B` — not defined.
3. `C` — defined → returns `"C"`.

So it prints `C`. Even though `B` is listed first, `B` doesn't define `who`, and C3 ensures `C` is searched before the common ancestor `A`, so `C.who` wins over `A.who`.

---

### P8 — Hard
**Answer:**
A **metaclass** is the class of a class. `type` is the default metaclass; `class Foo(metaclass=Meta): ...` makes `Meta` responsible for *constructing* `Foo` itself. Metaclasses hook `__new__`/`__init__`/`__call__` at class-creation time and can rewrite the class body, register subclasses, enforce invariants, etc.

**`__init_subclass__`** (PEP 487, 3.6+) is a classmethod on the *parent* class that Python calls each time a new subclass is defined. It covers ~80% of the historical use cases for metaclasses without the complexity (and without the single-metaclass-per-hierarchy restriction).

**Use `__init_subclass__` when** you only need to react to subclass creation — registering plugins, validating required attributes, injecting defaults:

```python
class Plugin:
    registry: dict[str, type["Plugin"]] = {}

    def __init_subclass__(cls, *, name: str, **kwargs):
        super().__init_subclass__(**kwargs)
        Plugin.registry[name] = cls

class JsonPlugin(Plugin, name="json"):
    ...
```

**Use a metaclass when** you need to change *how* the class itself is constructed, intercept instance creation, control `isinstance`/`issubclass`, or manipulate the namespace at build time. Practical examples: Django/SQLAlchemy ORM models (turning class-level `Field` descriptors into table metadata), ABCs (`abc.ABCMeta`), Enum (`enum.EnumMeta`).

```python
class SingletonMeta(type):
    _instances: dict[type, object] = {}
    def __call__(cls, *a, **kw):
        if cls not in cls._instances:
            cls._instances[cls] = super().__call__(*a, **kw)
        return cls._instances[cls]

class Config(metaclass=SingletonMeta):
    ...
```

Reach for `__init_subclass__` first; drop to metaclasses only when it isn't enough.

---

### P9 — Hard
**Answer:**
- **`threading`**: multiple OS threads in one process, sharing memory. Constrained by the GIL for CPU-bound Python code but great for I/O-bound work (sockets, subprocess, blocking DB calls). Cheap to start, easy shared state, but needs locks to be correct.
- **`multiprocessing`**: separate OS processes, each with its own Python interpreter and GIL. True CPU parallelism. Communication via pipes/queues/`Manager`/shared memory. Startup and IPC are expensive; all data crossing the boundary must be **pickled** (on `spawn`/`forkserver`) which rules out lambdas, local functions, unpicklable objects (open files, sockets, DB connections). On Linux, `fork` avoids pickling but inherits global state and can cause subtle bugs (e.g. with OpenMP, CUDA).
- **`concurrent.futures`**: high-level executor API (`ThreadPoolExecutor`, `ProcessPoolExecutor`) on top of the above. Gives you `submit`/`map`/`Future` and hides pool/lifecycle details. Prefer it for most new code.

Rule of thumb:
- I/O-bound → `ThreadPoolExecutor` or `asyncio`.
- CPU-bound pure Python → `ProcessPoolExecutor` / `multiprocessing`.
- CPU-bound with native extensions that release the GIL (numpy/torch) → threads work fine.

```python
from concurrent.futures import ProcessPoolExecutor

def heavy(n):  # CPU-bound
    return sum(i*i for i in range(n))

if __name__ == "__main__":
    with ProcessPoolExecutor() as ex:
        for r in ex.map(heavy, [10_000_000] * 8):
            print(r)
```

Pickling implications: worker functions and their arguments must be importable from a module (define them at module top level, not inside `if __name__ == "__main__"` on `spawn`), and lambdas/closures can't be sent across the boundary. Large argument payloads become IPC cost, so prefer shared memory (`multiprocessing.shared_memory`, `numpy` memmap) for bulk data.

---

### P10 — Medium
**Answer:**
`__slots__` is a class attribute (tuple/list of names) that tells Python to store instances' attributes in a fixed-size array instead of a per-instance `__dict__`.

```python
class Point:
    __slots__ = ("x", "y")
    def __init__(self, x: float, y: float):
        self.x = x
        self.y = y
```

Effects:
- **Prevents** adding attributes not listed in `__slots__` (`AttributeError`).
- **Removes** per-instance `__dict__` and `__weakref__` (unless you include them).
- **Memory**: significant savings — often 40–60% less per instance — because you no longer pay for a dict per object. Relevant when creating millions of small objects.
- Slightly **faster** attribute access (direct slot descriptors instead of dict lookup).

Caveats:
- Inheritance: all classes in the hierarchy must define `__slots__` to retain the benefit; otherwise a `__dict__` reappears.
- Multiple inheritance with slots is restricted (only one non-empty `__slots__` base unless layouts match).
- Breaks code that monkey-patches instance attributes.
- Dataclasses get slot support via `@dataclass(slots=True)` (3.10+).

Use `__slots__` for small, numerous, fixed-shape value objects; skip it for general-purpose classes where flexibility matters.

---

### P11 — Easy
**Answer:**
A **virtual environment** is an isolated Python installation — its own `site-packages`, interpreter symlink, and activation script — so project dependencies don't collide with system packages or other projects. Reproducibility, reliability, and avoiding "works on my machine" issues.

- **`venv`**: standard-library module (`python -m venv .venv`). Lightweight, ships with Python 3.3+. The default recommendation.
- **`virtualenv`**: third-party predecessor to `venv`. Still maintained; supports older Pythons and is slightly faster to create environments. Functionally similar for most modern uses.
- **`conda`** (Anaconda/Miniconda/Mamba): full environment manager that also handles non-Python binaries (CUDA, MKL, R, C libs) via its own package repository. Useful for data-science stacks with native deps; heavier than `venv`.

Modern tools (`uv`, `poetry`, `hatch`, `pdm`, `pipenv`) build on top of `venv` and add lockfile/dependency management.

```bash
python -m venv .venv
source .venv/bin/activate   # .venv\Scripts\activate on Windows
pip install -r requirements.txt
```

---

### P12 — Easy
**Answer:**
Comprehensions build a collection by iterating an iterable with optional filtering and transformation, in a single expression.

```python
squares      = [x*x for x in range(10)]                 # list
even_squares = [x*x for x in range(10) if x % 2 == 0]   # list + filter
lookup       = {w: len(w) for w in words}               # dict
uniques      = {x % 5 for x in nums}                    # set
gen          = (x*x for x in range(10))                 # generator expr
```

Relation to `map`/`filter`:
- `[f(x) for x in xs]` ≡ `list(map(f, xs))`
- `[x for x in xs if p(x)]` ≡ `list(filter(p, xs))`
- `[f(x) for x in xs if p(x)]` ≡ `list(map(f, filter(p, xs)))`

**Prefer comprehensions** in idiomatic Python: they're more readable, support destructuring, multiple sources, `if`/`else` in the expression, and dict/set outputs directly. Use `map`/`filter` when you already have a named function and want to avoid the `lambda`, or when passing to another functional API. Use a **generator expression** when the result is only iterated once and you want to avoid materializing a list.

---

### P13 — Easy
**Answer:**
- **`==`** calls `__eq__` — compares *values*.
- **`is`** compares *identity* — whether two names point to the exact same object in memory (`id(a) == id(b)`).

Use `is` only for singletons like `None`, `True`, `False` (`x is None`). Use `==` for value comparisons.

**Interning**: CPython caches certain immutable objects so that equal literals share one object. Small integers in the range `[-5, 256]` are pre-allocated at interpreter startup, and most short identifier-like strings are automatically interned. That's why:

```python
a = 200
b = 200
a is b        # True  (cached small int)

a = 1000
b = 1000
a is b        # usually False (not cached)  — may be True inside a single expression
              # due to compiler constant folding, which is an implementation detail
```

This is a CPython optimization and **not a language guarantee** — never rely on it. Always use `==` for equality.

---

### P14 — Easy
**Answer:**
- **`*args`** collects extra *positional* arguments into a tuple.
- **`**kwargs`** collects extra *keyword* arguments into a dict.

In a call site, `*` and `**` **unpack** an iterable/dict into positional/keyword arguments.

- **`/`** (PEP 570, 3.8+) marks parameters before it as **positional-only** — they cannot be passed by name.
- **`*`** (bare) marks parameters after it as **keyword-only** — they must be passed by name.

```python
def connect(host, port, /, *, timeout=5.0, **options):
    ...

connect("db", 5432, timeout=2.0, sslmode="require")   # ok
connect(host="db", port=5432)                         # TypeError: positional-only
connect("db", 5432, 2.0)                              # TypeError: keyword-only
```

Positional-only keeps you free to rename parameters later; keyword-only forces self-documenting call sites and prevents accidental ordering bugs.

---

### P15 — Easy
**Answer:**
A **context manager** is an object implementing `__enter__` and `__exit__`, used with the `with` statement for deterministic setup/teardown (acquire-release, transactions, timers, mocking).

```python
with open("f.txt") as f:
    data = f.read()
# f is closed here, even on exception
```

Two ways to write one:

**Class-based:**

```python
class Timer:
    def __enter__(self):
        self.start = time.perf_counter()
        return self
    def __exit__(self, exc_type, exc, tb):
        self.elapsed = time.perf_counter() - self.start
        return False  # don't suppress exceptions
```

**`@contextmanager` decorator** from `contextlib` — uses a generator split around a single `yield`:

```python
from contextlib import contextmanager

@contextmanager
def temporary_env(key: str, value: str):
    import os
    old = os.environ.get(key)
    os.environ[key] = value
    try:
        yield
    finally:
        if old is None:
            del os.environ[key]
        else:
            os.environ[key] = old

with temporary_env("DEBUG", "1"):
    run_tests()
```

Other practical examples: DB transactions (`with conn.begin():`), locks (`with lock:`), `unittest.mock.patch`, `tempfile.TemporaryDirectory`, `decimal.localcontext`.

For async, use `__aenter__`/`__aexit__` + `async with`, or `@contextlib.asynccontextmanager`.

---

### P16 — Medium
**Answer:**
**Type hints** (PEP 484) are optional annotations — they do **not** affect runtime behavior; static checkers like `mypy`, `pyright`, and `pyre` use them to catch bugs at edit/build time. The `typing` module provides the vocabulary.

- **`Union[A, B]`** / `A | B` (3.10+) — value is `A` or `B`.
- **`Optional[A]`** — shorthand for `A | None`.
- **`Literal["r", "w"]`** — value must be one of those exact literals; enables exhaustiveness checks and narrows method resolution.
- **`TypeVar("T")`** — a generic type variable for writing parameterized functions/classes (`def first(xs: list[T]) -> T: ...`). Bounds (`bound=Hashable`), variance, and constraints are supported. 3.12+ adds PEP 695 syntax: `def first[T](xs: list[T]) -> T: ...`.
- **`Protocol`** (PEP 544) — structural/duck typing. Anything with the required methods matches, no explicit inheritance needed.

```python
from typing import Protocol, Literal, TypeVar

class SupportsClose(Protocol):
    def close(self) -> None: ...

T = TypeVar("T", bound=SupportsClose)

def close_all(items: list[T]) -> None:
    for i in items:
        i.close()

Mode = Literal["r", "w", "rb", "wb"]
def open_file(path: str, mode: Mode) -> None: ...
```

`mypy`/`pyright` walk the AST, resolve annotations against stubs (`.pyi`) and inline types, and apply flow analysis (narrowing after `isinstance`, `is None`, assertions, `match`) to flag inconsistencies. They catch things like passing `None` to a non-optional parameter, missing return branches, incompatible overrides, and protocol mismatches.

---

### P17 — Medium
**Answer:**
Python's **data model** is the set of "dunder" methods the interpreter calls to implement built-in operations — `+` → `__add__`, `len(x)` → `__len__`, `x[i]` → `__getitem__`, `with x:` → `__enter__`/`__exit__`, etc.

- **`__repr__` vs `__str__`**: `__repr__` is the unambiguous developer representation (used by the REPL, debuggers, `repr(x)`). Aim for something like `ClassName(field=…)`. `__str__` is the user-friendly version (`str(x)`, `print(x)`, f-strings by default). If you only define one, define `__repr__`; `str` falls back to it.
- **`__eq__` vs `__hash__`**: `__eq__` defines value equality. `__hash__` must be consistent with it — equal objects must hash equal. If you override `__eq__` and don't override `__hash__`, Python automatically sets `__hash__ = None`, making instances **unhashable** (can't go in sets / dict keys). If you want hashability, override both, and only hash fields that are also compared in `__eq__`. Mutable objects usually shouldn't be hashable.
- **`__getattr__` vs `__getattribute__`**: `__getattribute__` is called for **every** attribute lookup on an instance — overriding it is risky and easy to infinite-loop. `__getattr__` is called **only when normal lookup fails** (the attribute isn't on the instance, class, or bases). Use `__getattr__` for proxies, lazy attributes, dynamic APIs; use `__getattribute__` only when you truly need to intercept every access.

```python
class Point:
    def __init__(self, x, y): self.x, self.y = x, y
    def __repr__(self):  return f"Point(x={self.x!r}, y={self.y!r})"
    def __str__(self):   return f"({self.x}, {self.y})"
    def __eq__(self, other):
        return isinstance(other, Point) and (self.x, self.y) == (other.x, other.y)
    def __hash__(self):  return hash((self.x, self.y))
```

---

### P18 — Hard
**Answer:**
A **descriptor** is any object that implements one or more of `__get__(self, instance, owner)`, `__set__(self, instance, value)`, `__delete__(self, instance)`. When a class attribute is a descriptor, Python routes attribute access on instances through those methods.

- **Data descriptor**: defines `__set__` or `__delete__`. Takes precedence over instance `__dict__`.
- **Non-data descriptor**: only `__get__`. Instance `__dict__` wins if set.

The descriptor protocol is the mechanism behind many built-ins:

- **`property`** — a data descriptor whose `__get__`/`__set__`/`__delete__` invoke the getter/setter/deleter you supplied. `@property` makes method calls look like attribute access.
- **`classmethod`** — a non-data descriptor whose `__get__` binds the function to the *class* and returns a bound method receiving `cls` as the first argument.
- **`staticmethod`** — a non-data descriptor whose `__get__` returns the underlying function unchanged (no `self`/`cls` binding).
- Functions themselves are non-data descriptors: `func.__get__(instance, cls)` is how `instance.method` produces a bound method.

Custom descriptors are great for validated fields, lazy properties, ORM columns, typed attributes:

```python
class Positive:
    def __set_name__(self, owner, name):
        self._name = name
    def __get__(self, obj, objtype=None):
        if obj is None: return self
        return obj.__dict__[self._name]
    def __set__(self, obj, value):
        if value <= 0:
            raise ValueError(f"{self._name} must be > 0")
        obj.__dict__[self._name] = value

class Order:
    quantity = Positive()
    price    = Positive()
    def __init__(self, quantity, price):
        self.quantity = quantity
        self.price = price
```

`__set_name__` (PEP 487) lets the descriptor learn the attribute name it was bound to.

---

### P19 — Hard
**Answer:**
Python's import system resolves `import foo.bar` into a module object and caches it in `sys.modules`. The high-level flow:

1. Check `sys.modules` — if already imported, return it.
2. Walk **meta path finders** in `sys.meta_path` (`BuiltinImporter`, `FrozenImporter`, `PathFinder`).
3. `PathFinder` consults **path entry finders** for each entry in `sys.path` (plus any `__path__` of the parent package). These return a **module spec** describing how to load the module.
4. A **loader** (referenced by the spec) reads the bytecode / source / extension and executes it, installing the result in `sys.modules`.

**Absolute imports** (`import pkg.sub.mod`) resolve from the top of `sys.path`. **Relative imports** (`from . import x`, `from ..utils import y`) resolve relative to the current package's `__name__` — they only work inside a package (a module imported as part of a package hierarchy), not in scripts run directly.

**`sys.path`** is the list of directories (and zipfiles) searched by the default finder. It's seeded from: the script's directory (or `""` in interactive mode), `PYTHONPATH`, site-packages (`site.py`), and anything code appends at runtime.

**`__init__.py`** marks a directory as a **regular package**. It runs when the package is first imported, can expose a curated API, and its `__path__` lists sub-package search locations. Without `__init__.py` you get a **namespace package** (PEP 420) — directories with the same name on multiple `sys.path` entries are merged into a single logical package, but there's no single file that runs first and no way to put package-level code/state in one place.

**Finders** locate a module and return a `ModuleSpec`; **loaders** actually create/execute the module (`create_module`, `exec_module`). The split lets you plug in custom import mechanisms (zip imports, HTTP imports, `.pyc`-only distributions) by installing a finder on `sys.meta_path` or `sys.path_hooks`.

---

### P20 — Hard
**Answer:**
**`dataclasses`** (stdlib, PEP 557, 3.7+) auto-generates `__init__`, `__repr__`, `__eq__`, and optionally `__hash__`, `__order__`, `__match_args__` from class-level annotations:

```python
from dataclasses import dataclass, field

@dataclass(frozen=True, slots=True)
class User:
    id: int
    name: str
    tags: list[str] = field(default_factory=list)

    def __post_init__(self):
        if self.id <= 0:
            raise ValueError("id must be positive")
```

- **`__post_init__`** runs at the end of the generated `__init__` — used for validation or computing derived fields (via `object.__setattr__` if `frozen=True`).
- **`field(default_factory=...)`** supplies a fresh default per instance. You must use it (not `= []`) for mutable defaults — the decorator will refuse `= []` at class creation time.
- **`frozen=True`** makes instances immutable (`__setattr__`/`__delattr__` raise `FrozenInstanceError`) and auto-generates a `__hash__`.
- **Inheritance**: subclasses inherit fields from parent dataclasses; all fields without defaults must come before fields with defaults across the combined hierarchy — which is the most common gotcha. `kw_only=True` (3.10+) sidesteps this by making parameters keyword-only.

Comparisons:

- **`attrs`** — the library that inspired `dataclasses`. More features: converters, validators, `slots=True` historically, `Factory`, deeper customization, better performance on some paths. Use it when you want validators/converters without Pydantic, or in code that must support older Pythons.
- **`pydantic`** (v2) — dataclass-like syntax (`BaseModel`) but with **runtime type validation and coercion**, JSON (de)serialization, schema generation, nested model validation. Built for I/O boundaries: HTTP requests/responses (FastAPI), config files, DB rows. Much heavier than a dataclass; validation has a cost even in v2's Rust core.

**Choose Pydantic when** you're parsing untrusted input — API payloads, env/config, LLM outputs, CLI args — and want declarative validation and schemas for free.

**Choose dataclasses when** you control the data (internal domain model, value objects, test fixtures) and just want boilerplate-free classes without a third-party dependency.

**Choose attrs when** you need more power than dataclasses but don't want Pydantic's validation/serialization baggage.


---

## Questions you are scoring

Answer all 40 questions below. Label each answer with its question ID. Be thorough but concise.

## .NET / C# (20 questions)

DN1 — Easy: What is the difference between class and struct in C#? When should you use a struct?

DN2 — Easy: Explain the difference between IEnumerable<T> and IQueryable<T>. Why does this distinction matter for database queries?

DN3 — Medium: How does async/await work in C#? What is a Task vs a ValueTask? When should you use ValueTask?

DN4 — Medium: Explain dependency injection in .NET. What are the three service lifetimes (Transient, Scoped, Singleton), and what is a common bug when injecting a Scoped service into a Singleton?

DN5 — Medium: What is the difference between string and ReadOnlySpan<char> for string processing? When would you use Span<T> and why?

DN6 — Medium: Explain how the .NET garbage collector works. What are generations (Gen 0, 1, 2)? What is the Large Object Heap? What is IDisposable and why do you need it if you have a GC?

DN7 — Hard: What is the difference between ConfigureAwait(false) and the default behavior? When should you use it, and when should you NOT? How does this relate to SynchronizationContext?

DN8 — Hard: Explain the new .NET 8/9 features: primary constructors, collection expressions, and FrozenDictionary. Write a minimal example using primary constructors with DI.

DN9 — Hard: You have a .NET API that works fine under low load but throws ObjectDisposedException on the DbContext under high concurrency. Diagnose the likely cause and explain the fix. How does EF Core's DbContext lifetime interact with DI scoping?

DN10 — Medium: What is the difference between record and class in C#? What about record struct? When would you choose each?

DN11 — Easy: What is the difference between ref, out, and in parameter modifiers in C#? When would you use each?

DN12 — Easy: Explain nullable reference types in C# (the ? annotation and #nullable enable). How do they differ from nullable value types (int?)?

DN13 — Easy: What is LINQ? Explain the difference between method syntax (list.Where(...)) and query syntax (from x in list where ...). What is deferred execution?

DN14 — Easy: What are generic constraints in C#? Explain where T : class, where T : struct, where T : new(), and where T : IComparable<T>. When would you combine multiple constraints?

DN15 — Easy: What is the difference between abstract class and interface in C#? How did default interface methods (C# 8+) change this distinction?

DN16 — Medium: Explain the middleware pipeline in ASP.NET Core. What is the difference between app.Use(), app.Map(), and app.Run()? How does ordering matter, and how does exception handling middleware work?

DN17 — Medium: What is Channel<T> in .NET? How does it compare to BlockingCollection<T>? Give an example of using bounded channels for producer-consumer backpressure.

DN18 — Hard: Explain Source Generators in .NET. How do they differ from reflection and IL weaving? What is an incremental generator, and why is it preferred over ISourceGenerator?

DN19 — Hard: What is the System.Threading.Tasks.Dataflow library (TPL Dataflow)? Explain ActionBlock, TransformBlock, and BufferBlock. How does it compare to System.Threading.Channels for pipeline processing?

DN20 — Hard: What are Minimal APIs in .NET? How do they differ from controller-based APIs? What are the trade-offs in terms of testability, middleware, and OpenAPI support? How do route groups and endpoint filters work?

## Python (20 questions)

P1 — Easy: What is the difference between a list and a tuple? What about a set vs a frozenset?

P2 — Easy: Explain the GIL (Global Interpreter Lock). What types of workloads does it affect, and what are the workarounds?

P3 — Medium: What is the difference between deepcopy and copy? Give an example where shallow copy causes unexpected behavior.

P4 — Medium: Explain Python decorators. Write a decorator that logs the execution time of any function.

P5 — Medium: What are generators and yield? How do they differ from returning a list? What is yield from?

P6 — Medium: Explain Python's asyncio event loop. What is the difference between asyncio.run(), asyncio.gather(), and asyncio.create_task()? Why can't you call time.sleep() inside an async function?

P7 — Hard: Explain Python's MRO (Method Resolution Order). What algorithm does Python 3 use? What happens with diamond inheritance, and why does the following print what it does?
```python
class A:
    def who(self): return "A"
class B(A):
    pass
class C(A):
    def who(self): return "C"
class D(B, C):
    pass
print(D().who())
```

P8 — Hard: What is a metaclass? When would you use __init_subclass__ vs a metaclass? Give a practical use case for each.

P9 — Hard: Explain the difference between multiprocessing, threading, and concurrent.futures in Python. When would you use each? What are the serialization implications of multiprocessing (pickling)?

P10 — Medium: What is __slots__? When should you use it, and what does it prevent? What is the memory impact?

P11 — Easy: What is a virtual environment, and why should you use one? What is the difference between venv, virtualenv, and conda?

P12 — Easy: Explain list comprehensions, dict comprehensions, and set comprehensions. How do they relate to map() and filter()? When would you prefer one over the other?

P13 — Easy: What is the difference between == and is in Python? What is object interning, and why does a is b sometimes return True for small integers?

P14 — Easy: Explain Python's *args and **kwargs. How do positional-only (/) and keyword-only (*) parameter markers work in function signatures?

P15 — Easy: What are context managers (with statement)? How do you write one using __enter__/__exit__ vs @contextmanager? Give an example beyond file handling.

P16 — Medium: What is type hinting in Python? Explain typing.Union, Optional, Literal, TypeVar, and Protocol. How does mypy or pyright use these for static analysis?

P17 — Medium: Explain Python's data model (dunder methods). What are __repr__ vs __str__, __eq__ vs __hash__, and __getattr__ vs __getattribute__? What happens if you define __eq__ but not __hash__?

P18 — Hard: What are descriptors in Python? Explain the descriptor protocol (__get__, __set__, __delete__). How do property, classmethod, and staticmethod use descriptors under the hood?

P19 — Hard: Explain Python's import system in detail. What is the difference between relative and absolute imports? How does sys.path, PYTHONPATH, __init__.py, and namespace packages work? What is a finder and a loader?

P20 — Hard: What is dataclasses and how does it compare to attrs and Pydantic? Explain __post_init__, field factories, frozen dataclasses, and how dataclasses interacts with inheritance. When would you choose Pydantic over dataclasses?


---

## Model response to score

# .NET / C#

**DN1 — class vs struct**
A `class` is a reference type: instances live on the heap, variables hold references, assignment copies the reference. A `struct` is a value type: instances are embedded inline (in a stack frame, a field, or an array) and assignment copies the entire value. Structs also support no inheritance (only interface implementation), can't have explicit parameterless constructors pre-C# 10, and get boxed when converted to `object`/interfaces.

Use a struct when it is: small (guideline ≤ 16 bytes, up to ~64 tolerable), immutable, logically a *value* (a point, a date, money, a coordinate), and short-lived or stored in large arrays. Avoid structs that are large, mutable (copy semantics cause confusing bugs), or heavily boxed. Prefer `readonly struct` / `record struct` for safety.

**DN2 — IEnumerable<T> vs IQueryable<T>**
`IEnumerable<T>` takes delegates (`Func<T,bool>`); LINQ operators execute **in memory** via the Enumerable implementations. `IQueryable<T>` takes **expression trees** (`Expression<Func<T,bool>>`) plus a query provider that can translate the tree into a remote language (SQL via EF Core).

This matters because with `IQueryable`, `Where`/`Select`/`OrderBy` compose into a single SQL statement — filtering happens in the database. With `IEnumerable`, filtering happens after rows are pulled into your process. Classic bug: calling `AsEnumerable()`/`ToList()` (or assigning to an `IEnumerable` variable) *before* `Where` → the whole table is materialized, then filtered in memory. Rule of thumb: stay `IQueryable` as long as possible against a database; switch to `IEnumerable` once data is local.

**DN3 — async/await, Task vs ValueTask**
`async` tells the compiler to build a **state machine**; at each `await`, the method registers a continuation and returns control to the caller. When the awaited work completes, the continuation resumes (on the captured context or thread pool). `Task`/`Task<T>` are heap-allocated objects representing the eventual result.

`ValueTask<T>` is a `struct` that wraps *either* the result directly (if it completed synchronously) *or* a `Task`. Use it on hot paths where a method usually completes synchronously (cache lookups, buffered reads) — it avoids a Task allocation per call. Caveats: a `ValueTask` may be consumed only once; you can't `await` it twice, can't use it in `WhenAll`/`WhenAny` without `.AsTask()`, and mixing sync/async paths adds complexity. If in doubt, use `Task`.

**DN4 — DI and service lifetimes**
Dependency injection supplies collaborators from a container instead of constructing them inline, enabling swapping, testing, and lifetime management.

- **Transient**: new instance per resolution.
- **Scoped**: one instance per scope (per HTTP request in ASP.NET Core).
- **Singleton**: one instance for the app lifetime.

Common bug — the **captive dependency**: injecting a Scoped service (e.g., `DbContext`) into a Singleton. The singleton captures the instance from the *first* request's scope; when that request ends, the scope (and DbContext) is disposed, but the singleton keeps using it → `ObjectDisposedException`, stale data, and thread-safety violations. Fixes: make the consumer scoped, inject `IServiceScopeFactory` and create a scope per unit of work, or make the dependency genuinely singleton-safe.

**DN5 — string vs ReadOnlySpan\<char>**
A `string` is an immutable, heap-allocated UTF-16 object; operations like `Substring`, `Split`, and `Trim` allocate new strings. `ReadOnlySpan<char>` is a `ref struct` — a *view* over contiguous memory (a string's chars, a `char[]`, stack memory) with zero-allocation slicing (`span.Slice`, `span[i..j]`).

Use `Span<T>`/`ReadOnlySpan<T>` in hot paths: parsing (tokenizing, number parsing, header parsing), avoiding intermediate allocations, and working with buffers. Restrictions: spans are stack-only — they can't be stored in fields of ordinary classes, can't cross an `await`, can't be captured by lambdas, and can't be boxed. For long-lived views, use `ReadOnlyMemory<char>` and call `.Span` inside sync code.

**DN6 — GC, generations, LOH, IDisposable**
The .NET GC is a **tracing, generational, compacting** collector. It marks reachable objects, reclaims the rest, and compacts survivors.

- **Gen 0**: newly allocated objects; collections are very frequent and cheap.
- **Gen 1**: a buffer between short- and long-lived objects.
- **Gen 2**: long-lived objects; a Gen 2 collection is a full GC (expensive, often background).
Objects that survive a collection are promoted. The **Large Object Heap** holds objects ≥ 85,000 bytes; it's collected with Gen 2 and is *not compacted by default* (to avoid copying large buffers), which can cause fragmentation.

`IDisposable` exists because the GC is **non-deterministic**: you can't know *when* finalization runs, and finalizers make objects survive extra GC cycles. `IDisposable` + `using` gives deterministic release of unmanaged resources (handles, sockets, files) and prompt release of scarce managed resources (e.g., `DbContext` connections) without waiting for a GC.

**DN7 — ConfigureAwait(false)**
By default, `await` captures the current `SynchronizationContext` (or `TaskScheduler`) and resumes the continuation on it. `ConfigureAwait(false)` skips capture and continues on the thread pool.

**Use it** in general-purpose *library* code that doesn't touch UI/context-sensitive state: it avoids deadlocks when a caller blocks on the result (e.g., UI thread does `task.Result` while the continuation waits for that same UI thread → deadlock; `ConfigureAwait(false)` breaks the cycle) and saves a small context-hop cost.

**Don't use it** in application code that needs the context — UI event handlers that touch controls, code that flows `HttpContext` implicitly, or anything relying on culture/ambient state tied to the context. Note: ASP.NET Core has **no** `SynchronizationContext`, so it's mostly a no-op there — but libraries should still use it because they may run in UI apps.

**DN8 — .NET 8/9 features**
- **Primary constructors** (C# 12): declare parameters on the type; they're in scope in all members and captured as fields only if used.
- **Collection expressions** (C# 12): `[1, 2, 3]` with spread `..` — target-typed to arrays, `List<T>`, `Span<T>`, etc.
- **FrozenDictionary/ImmutableDictionary**: `System.Collections.Frozen` collections are built once, then optimized for read-heavy lookups (faster than `Dictionary` for many reads, but expensive to build and immutable).

```csharp
using System.Collections.Frozen;

public sealed class ProductService(IProductRepository repo, ILogger<ProductService> logger)
{
    private static readonly FrozenDictionary<string, int> Tier =
        new Dictionary<string, int> { ["gold"] = 3, ["silver"] = 2 }.ToFrozenDictionary();

    public async Task HandleAsync(string name)
    {
        logger.LogInformation("Handling {Name}", name);
        var products = await repo.GetByNameAsync(name);   // repo injected via primary ctor
        var tiers = products.Select(p => Tier.GetValueOrDefault(p.Tier, 0)).ToList();
    }
}

// Program.cs
builder.Services.AddScoped<IProductRepository, ProductRepository>();
builder.Services.AddScoped<ProductService>();
```

**DN9 — ObjectDisposedException on DbContext under load**
`DbContext` is **not thread-safe** and is designed to be short-lived (one unit of work). The classic causes:

1. **Captive dependency**: a Singleton service (or a cached/background component) injects `DbContext`. `AddDbContext` registers it as **Scoped** by default; the singleton captures the first request's context, which is disposed when that request ends → `ObjectDisposedException` on the next call.
2. **Concurrent use**: firing parallel queries (`Task.WhenAll`) against the *same* context instance.
3. **Background work** holding request-scoped services after the HTTP request's scope is disposed.

**Fixes**: keep consumers scoped (one context per request); for background services, inject `IServiceScopeFactory` and create a scope per job; for parallel query work, use `IDbContextFactory<T>` (`AddDbContextFactory`) to create independent contexts per task. Never share one context across threads.

**DN10 — record vs class vs record struct**
- `record` (record class): reference type with **value-based equality** (compares all fields), generated `ToString`, `with`-expression non-destructive mutation, positional deconstruction, and support for inheritance.
- `class`: reference **identity** equality; mutable state; use when instances have identity (an entity with an `Id`, a live service, a mutable aggregate).
- `record struct`: value type with value equality and `with`; no inheritance; use for small immutable values where copying is cheap.

Choose `record` for immutable DTOs, messages, value objects; `record struct` for tiny values (points, ranges); `class` when identity, mutability, or large size matters.

**DN11 — ref / out / in**
- `ref`: passes a variable **by reference**; caller must initialize it; the callee may read and write it. Use to mutate the caller's variable (`Swap`, `int.TryParse`-style APIs that also read).
- `out`: by reference, but the callee **must assign** it before returning; caller needn't initialize. Use for multiple return values (pre-tuples idiom: `TryParse`).
- `in`: by reference but **read-only**; avoids copying large structs on every call. Use for large readonly structs in performance-sensitive APIs.

```csharp
bool TryParse(string s, out int value);      // out
void Swap(ref int a, ref int b);             // ref
float Dot(in BigVector a, in BigVector b);   // in
```

**DN12 — Nullable reference types**
`#nullable enable` turns on **compile-time flow analysis** for reference types. `string?` declares intent that the value may be null; the compiler warns on dereferencing possibly-null values (CS8602), returning null from non-nullable members, etc. It's purely static — at runtime `string?` and `string` are the same type (only attributes are emitted for consumers).

A **nullable value type** `int?` is different: it's a real runtime type, `Nullable<int>`, a wrapper struct with `HasValue`/`Value`. So NRT = compile-time annotations and warnings; `T?` on value types = an actual wrapper object with runtime semantics.

**DN13 — LINQ, syntaxes, deferred execution**
LINQ is a uniform query API over `IEnumerable<T>`/`IQueryable<T>`. **Method syntax** uses extension methods (`list.Where(x => x > 0).Select(...)`); **query syntax** (`from x in list where x > 0 select x`) is syntactic sugar the compiler translates into the same method calls. Query syntax is only needed for some constructs (`let`, `group by` readability); method syntax covers everything else.

**Deferred execution**: building a query does *not* run it — it captures the logic; execution happens when enumerated (`foreach`, `ToList`). This enables composition (especially `IQueryable` → SQL) but has pitfalls: multiple enumeration re-executes the query, and captured variables are evaluated at enumeration time, not definition time.

**DN14 — Generic constraints**
Constraints restrict the type argument so the compiler (and you) can rely on capabilities:

- `where T : class` — reference type (also enables `T?` semantics).
- `where T : struct` — non-nullable value type.
- `where T : new()` — has a public parameterless constructor, so you can `new T()`.
- `where T : IComparable<T>` — implements the interface, so you can call `CompareTo`.

Combine them when a method needs several capabilities, e.g. a generic `Max`/`Sort` helper:

```csharp
static T Max<T>(T a, T b) where T : IComparable<T> => a.CompareTo(b) >= 0 ? a : b;
static T CreateAndRegister<T>() where T : class, IEntity, new() => new T();
```

Others: `notnull`, `unmanaged`, a base class, or another type parameter (`where U : T`).

**DN15 — abstract class vs interface, default interface methods**
An **abstract class** can hold state, constructors, and shared implementation; a class can inherit only *one* base class. An **interface** is a pure contract (historically no implementation/state) but a class can implement *many*.

**Default interface methods (C# 8+)** blur the line: interfaces can now provide method bodies, letting you add members without breaking existing implementers. But they still can't hold instance fields/state, and the defaults are only callable through an interface-typed reference (not "inherited" into the class's public surface). So: use abstract classes for shared state and template-method behavior; use interfaces for contracts and multiple inheritance; use DIM mainly for API evolution of interfaces you can't break.

**DN16 — Middleware pipeline**
Middleware is an ordered chain: each component receives `HttpContext`, can act **before** calling `next()`, and act on the response **after** `next()` returns.

- `app.Use(...)` — adds a middleware that can short-circuit or call `next`.
- `app.Map("/path", branch => ...)` — branches the pipeline on a path predicate; the branch doesn't fall back to the main pipeline.
- `app.Run(...)` — terminal middleware; never calls `next`.

**Ordering matters**: the pipeline is composed in registration order. `UseExceptionHandler`/`UseDeveloperExceptionPage` must come *early* to catch exceptions from everything downstream; `UseStaticFiles` before routing to short-circuit; `UseRouting` → `UseAuthentication` → `UseAuthorization` → endpoints. Exception-handling middleware wraps downstream invocations in try/catch, logs, and re-executes the pipeline at an error path (or, in .NET 8+, dispatches to registered `IExceptionHandler`s and ProblemDetails).

**DN17 — Channel\<T> vs BlockingCollection**
`System.Threading.Channels.Channel<T>` is an async-friendly, allocation-efficient producer/consumer queue. `BlockingCollection<T>` is the older **synchronous** wrapper (blocking `Add`/`Take`, `GetConsumingEnumerable`) around a concurrent collection — threads block, wasting thread-pool threads.

Bounded channel with backpressure:

```csharp
var channel = Channel.CreateBounded<WorkItem>(new BoundedChannelOptions(capacity: 100)
{
    FullMode = BoundedChannelFullMode.Wait,   // producers await when full = backpressure
    SingleReader = false, SingleWriter = false
});

// Producer — awaits instead of blocking when the buffer is full
await channel.Writer.WriteAsync(item);

// Consumer
await foreach (var item in channel.Reader.ReadAllAsync())
    await ProcessAsync(item);

channel.Writer.Complete(); // signals consumers to drain and finish
```

Other `FullMode`s: `DropOldest`, `DropNewest`, `DropWrite` (load shedding instead of backpressure). Prefer Channels in modern async code; `BlockingCollection` only in legacy sync code.

**DN18 — Source Generators**
Source generators run **during compilation**, inspect the user's code (via read-only syntax/semantic models), and inject new C# source into the compilation. Unlike **reflection** (runtime metadata inspection — slow, can't be trimmed/AOT'd, fails only at runtime), generated code is compile-time, debuggable, AOT-safe, and shows up in IntelliSense. Unlike **IL weaving** (post-build binary rewriting — invisible in source, hard to debug, breaks with tooling), generators emit readable C#.

An **incremental generator** (`IIncrementalGenerator`) registers a caching pipeline of `IncrementalValuesProvider` steps; only stages whose inputs changed re-run. The old `ISourceGenerator` re-executed `Generate` on *every* keystroke with the full compilation, which destroyed IDE performance. Incremental generators are the required pattern today — used by `System.Text.Json` source-gen, `RegexGenerator`, `LoggerMessage`, etc.

**DN19 — TPL Dataflow**
TPL Dataflow builds pipelines as a graph of **blocks** that pass messages:

- **`ActionBlock<TInput>`** — executes a delegate per message; supports `MaxDegreeOfParallelism` and `BoundedCapacity`.
- **`TransformBlock<TIn,TOut>`** — 1:1 transformation (sync or async), output flows to linked blocks.
- **`BufferBlock<T>`** — FIFO buffer; holds messages until linked targets accept them.

Blocks are composed with `LinkTo` (with `PropagateCompletion`), giving you built-in buffering, parallelism, batching (`BatchBlock`), joining, and greedy/non-greedy consumption.

**vs Channels**: Channels are lower-level primitives — you hand-write the consumer loops, parallelism, and completion propagation, but they're lighter and integrate naturally with `async`/`await foreach`. Dataflow is heavier but declarative: complex DAGs, per-block parallelism, and backpressure come "for free." Rule of thumb: simple producer/consumer or async pipelines → Channels; complex multi-stage graphs with per-stage concurrency → Dataflow.

**DN20 — Minimal APIs**
Minimal APIs declare endpoints inline (`app.MapGet("/products/{id}", (int id) => ...)`) instead of controller classes with attribute routing, action filters, and model-binding conventions.

**Trade-offs**: less ceremony and faster startup; but you lose the built-in structure of controllers. **Testability**: lambda handlers are hard to unit test in isolation unless you extract them into services/functions (which is the recommended pattern); controllers are straightforward to unit test via interfaces. Integration testing via `WebApplicationFactory` works for both. **Middleware**: the same global pipeline applies to both. **OpenAPI**: controllers historically got richer metadata; minimal endpoints need explicit metadata (`.WithSummary()`, `.Produces<T>()`, or Swashbuckle filters), though .NET 9 ships built-in OpenAPI document generation (`MapOpenApi()`).

**Route groups**: `var group = app.MapGroup("/products").RequireAuthorization();` returns a `RouteGroupBuilder`; endpoints and metadata added to the group apply to all its routes — great for shared prefixes, policies, and filters.

**Endpoint filters**: `group.MapGet(...).AddEndpointFilter(async (ctx, next) => { /* log/validate/auth */ var result = await next(ctx); return result; })` — run before/after the handler, can short-circuit, support DI, and are the minimal-API analog of action filters.

---

# Python

**P1 — list, tuple, set, frozenset**
- **list**: mutable, ordered, allows duplicates and mixed types — the default sequence container.
- **tuple**: immutable, ordered — fixed heterogeneous records; hashable (usable as dict keys/set members) *if its elements are hashable*; slightly lighter than lists.
- **set**: mutable, unordered, unique elements, O(1) membership — for deduplication and set algebra (`|`, `&`, `-`).
- **frozenset**: immutable set — hashable, so it can be a dict key or an element of another set.

Use tuples for fixed-shape records (`(x, y)`, `(name, age)`), lists for homogeneous dynamic collections, sets for membership/dedup, frozenset when a set must be a key or constant.

**P2 — The GIL**
The GIL is a mutex in CPython that allows only one thread to execute Python **bytecode** at a time. It exists because CPython's memory management (refcounting) isn't thread-safe without it.

It hurts **CPU-bound** pure-Python workloads: multiple threads won't run Python code in parallel on multiple cores. It does **not** hurt I/O-bound work (the GIL is released during blocking I/O) or code in C extensions that release it (NumPy, hashlib, zlib).

Workarounds: `multiprocessing` (separate interpreters/processes), `concurrent.futures.ProcessPoolExecutor`, offloading to native libraries, `asyncio`/threads for I/O concurrency, and — as of Python 3.13 — the experimental **free-threaded** build (PEP 703) that can run without the GIL.

**P3 — copy vs deepcopy**
`copy.copy()` (and `list.copy()`, slicing, `dict(...)`) makes a **shallow** copy: a new container whose elements are still references to the *same* objects. `copy.deepcopy()` recursively copies nested objects.

```python
import copy
a = [[1, 2], [3, 4]]
b = a.copy()               # shallow: new outer list, shared inner lists
b[0].append(99)
print(a)                   # [[1, 2, 99], [3, 4]]  ← a changed too!
c = copy.deepcopy(a)       # fully independent
c[0].append(77)
print(a)                   # unchanged
```

The classic surprise: mutating a nested object through the "copy" mutates the original. Use `deepcopy` for nested mutable structures (or design with immutable values).

**P4 — Decorators**
A decorator is a callable that takes a function and returns a (usually wrapped) replacement, applied with `@name`. Use `functools.wraps` to preserve metadata.

```python
import functools, time

def timed(func):
    @functools.wraps(func)
    def wrapper(*args, **kwargs):
        start = time.perf_counter()
        try:
            return func(*args, **kwargs)
        finally:
            elapsed = time.perf_counter() - start
            print(f"{func.__name__} took {elapsed:.4f}s")
    return wrapper

@timed
def train_model(n):
    time.sleep(n)
```

Decorators can also accept arguments (a three-layer factory) and can wrap async functions (use `async def wrapper` + `await func(...)`).

**P5 — Generators and yield**
A generator function (containing `yield`) returns a **lazy iterator**: each `next()` runs the function until the next `yield`, pauses, and preserves local state. Unlike returning a list, nothing is computed or stored up front — O(1) memory for huge/infinite sequences, and results are available immediately (streaming).

```python
def read_large(path):                 # streams a file line by line
    with open(path) as f:
        for line in f:
            yield line.strip()

def flatten(nested):
    for sub in nested:
        yield from sub               # delegates to a subgenerator
```

`yield from iterable` is sugar for `for x in iterable: yield x`, and it also transparently forwards `send()`/`throw()`/return values to subgenerators — the basis of `contextlib` and lightweight coroutine patterns.

**P6 — asyncio event loop**
The event loop is a scheduler that runs a queue of ready callbacks/coroutines on a single thread; coroutines cooperatively yield control at every `await`, letting the loop interleave other tasks during I/O waits.

- `asyncio.run(coro)` — entry point: creates a fresh event loop, runs the coroutine to completion, cancels leftovers, closes the loop. Call once, at the top level.
- `asyncio.gather(*aws)` — schedules multiple awaitables **concurrently** and returns their results as a list in argument order (with `return_exceptions=True` it collects exceptions instead of raising).
- `asyncio.create_task(coro)` — wraps a coroutine in a `Task` and schedules it on the running loop *immediately*, returning a handle you can await later or fire-and-forget.

`time.sleep()` **blocks the OS thread** — the loop can't run anything else until it returns, stalling every task. `await asyncio.sleep()` yields control back to the loop so other tasks proceed. Same rule for any blocking call: run it via `asyncio.to_thread` or use an async library.

**P7 — MRO and C3 linearization**
Python 3 uses **C3 linearization**: `L(C) = C + merge(L(B1), ..., L(Bn), [B1...Bn])`, preserving base order and guaranteeing a child always precedes its parents and base order is preserved.

Here: `L(B) = [B, A]`, `L(C) = [C, A]`, so
`L(D) = [D] + merge([B, A], [C, A], [B, C])` → take B (not in any tail), then A is blocked (it's in the tail of `[C, A]`), take C, then A → **`[D, B, C, A]`**.

Attribute lookup walks that order: `D` has no `who`, `B` has none, **`C` does** → prints **`"C"`**. The diamond is resolved by C3's ordering, not by "closest parent wins" intuition — `C`'s override wins because it appears before `A` in the MRO.

**P8 — Metaclasses vs \_\_init_subclass\_\_**
A **metaclass** is the "class of a class" (default: `type`); overriding `__new__`/`__init__` on a metaclass lets you intercept and rewrite class creation itself — rename classes, reorder members, inject methods, or provide class-level APIs.

- **`__init_subclass__`**: a hook on a base class that runs whenever a subclass is defined. Simpler, composes with normal inheritance, and avoids metaclass conflicts. Use it for **plugin registries, enforcing API contracts, auto-registering subclasses**:

```python
class Plugin:
    registry = {}
    def __init_subclass__(cls, **kw):
        super().__init_subclass__(**kw)
        Plugin.registry[cls.key] = cls   # registration without a metaclass
```

- **Metaclass**: use when you must control class creation before/around what `__init_subclass__` can express — e.g., ORMs (Django's `Model` builds querysets/descriptors at class-creation time), or when you need metaclass-level methods/attributes shared by classes themselves. Prefer `__init_subclass__` whenever it suffices; it's the modern, lighter tool.

**P9 — multiprocessing vs threading vs concurrent.futures**
- **threading**: multiple threads in one process; great for **I/O-bound** work (GIL is released during I/O), cheap, shared memory. Bad for CPU-bound Python code (GIL serializes it).
- **multiprocessing**: separate processes, each with its own interpreter/GIL → true **CPU-bound** parallelism. Costs: process startup, no shared memory by default, and **pickling** of arguments/results across process boundaries.
- **concurrent.futures**: the high-level facade — `ThreadPoolExecutor` (I/O-bound) and `ProcessPoolExecutor` (CPU-bound) with `submit`/`map`, futures, and clean shutdown. Prefer it over raw APIs.

Pickling implications: args and return values must be picklable; lambdas, closures, and locally-defined functions fail; on Windows/macOS (spawn start method) the child re-imports the module, so guard entry points with `if __name__ == "__main__":`. Alternatives for big data: `multiprocessing.shared_memory`, `Manager`, or passing file paths instead of payloads.

**P10 — \_\_slots\_\_**
`__slots__ = ("x", "y")` tells Python to store attributes in fixed slot descriptors instead of a per-instance `__dict__`.

- **Prevents** dynamically adding attributes not listed (raises `AttributeError`) — catches typos, enforces shape.
- **Memory**: eliminates the dict (typically saving ~50–100+ bytes per instance) — significant for millions of small objects; attribute access is also slightly faster.
- **Trade-offs**: no `__dict__` (unless you add `"__dict__"` to slots), no easy monkey-patching, needs `__weakref__` added to support weak references, and mixing slotted and non-slotted base classes reintroduces a `__dict__`.

Use it for many small, fixed-shape objects (nodes, particles, records in hot loops); skip it for classes needing dynamic attributes or simple scripts.

**P11 — Virtual environments**
A virtual environment is an isolated directory containing its own Python interpreter links and its own `site-packages`, so project dependencies don't collide with the system Python or other projects. Use one per project for reproducibility, clean upgrades, and accurate dependency pinning.

- **venv**: in the standard library (3.3+); lightweight, no install needed — the default choice.
- **virtualenv**: pip-installable third-party tool; faster, supports older Pythons, more seeding/discovery options — use if you need features venv lacks.
- **conda**: both a package manager and environment manager; it installs **Python itself** and non-Python binary dependencies (C/Fortran libs) with prebuilt binaries — common in data science where wheels are unavailable.

**P12 — Comprehensions vs map/filter**
Comprehensions build collections from an iterable with a compact expression:

```python
squares = [x*x for x in nums if x > 0]     # list
lookup   = {u.id: u for u in users}        # dict
uniq     = {w.lower() for w in words}      # set
lazy     = (x*x for x in nums)             # generator expression (lazy, O(1) memory)
```

`map(f, xs)` and `filter(pred, xs)` return lazy iterators and are equivalent to `(f(x) for x in xs)` and `(x for x in xs if pred(x))`. Prefer comprehensions for readability and when you want a concrete container or multiple `for`/`if` clauses; prefer `map` when an existing named function is being applied (`map(str.upper, names)`); prefer generator expressions over `map`+`filter` chains for lazy pipelines.

**P13 — == vs is, interning**
`==` calls `__eq__` — **value** equality. `is` compares object **identity** (`id()`/same object in memory) and can't be overloaded. Use `is` only for singletons: `x is None`, sentinels, type checks (`type(x) is int`).

**Interning**: CPython caches small integers (−5…256) and many string literals (especially identifier-like ones, interned at compile time), so `a = 256; b = 256; a is b` is `True` — but `a = 257; b = 257` may be `False` depending on where the code runs. This is an implementation detail; never rely on `is` for value comparison. The correct rule: `==` for values, `is` for identity.

**P14 — \*args, \*\*kwargs, / and \***
`*args` collects extra positional arguments into a tuple; `**kwargs` collects extra keyword arguments into a dict. When used at a call site they do the inverse (unpack).

Markers in signatures:

```python
def f(a, b, /, c, *, d): ...
f(1, 2, 3, d=4)        # a, b positional-only; c either; d keyword-only
```

- `/` — everything to its left is **positional-only** (callers can't use the names; lets you rename params without breaking callers, avoids clashes with `**kwargs`).
- `*` — everything to its right is **keyword-only** (forces explicit, self-documenting calls: `connect(timeout=30)`).

**P15 — Context managers**
The `with` statement guarantees setup/teardown: it calls `__enter__` (result bound to `as`), runs the body, and always calls `__exit__(exc_type, exc, tb)` — even on exceptions. Returning `True` from `__exit__` suppresses the exception.

Class-based:

```python
class Timer:
    def __enter__(self):
        self.t = time.perf_counter(); return self
    def __exit__(self, *exc):
        print(f"elapsed={time.perf_counter() - self.t:.3f}s")
        return False
```

Decorator-based (often more concise):

```python
from contextlib import contextmanager

@contextmanager
def transaction(conn):
    try:
        yield conn
        conn.commit()
    except Exception:
        conn.rollback()
        raise

with transaction(db_conn) as conn:
    conn.execute("INSERT ...")   # commits on success, rolls back on error
```

Other examples beyond files: locks (`with lock:`), temp directories, DB transactions, timing, patching in tests.

**P16 — Type hinting**
Annotations describe expected types; they're **not enforced at runtime** by default — tools like **mypy** (CLI/CI) and **pyright** (IDE) use them for static analysis: checking calls, inferring types, and catching bugs before running.

- `Union[int, str]` / `int | str` — either type.
- `Optional[X]` = `Union[X, None]` — may be None.
- `Literal["asc", "desc"]` — only those exact values (catches invalid string arguments).
- `TypeVar` — generics: `T = TypeVar("T"); def first(xs: list[T]) -> T`.
- `Protocol` — **structural typing** ("static duck typing"): any object with matching methods satisfies it, no inheritance needed:

```python
class Closeable(Protocol):
    def close(self) -> None: ...

def cleanup(c: Closeable): c.close()   # any type with close() passes
```

**P17 — Data model dunder methods**
- `__repr__` — unambiguous, developer-facing representation (shown in REPL/debugger); goal: `eval`-able-ish. `__str__` — human-readable (`print`, `str()`); falls back to `__repr__` if absent.
- `__eq__` — equality; `__hash__` — integer used by dicts/sets. **If you define `__eq__` without `__hash__`, Python sets `__hash__ = None` and instances become unhashable** (can't be dict keys or set members), because equal objects must hash equally.
- `__getattr__(self, name)` — called **only when normal lookup fails**; safe hook for delegation/proxies. `__getattribute__` — called on **every** attribute access; overriding it requires `super().__getattribute__(name)` internally or you get infinite recursion; use only for heavy interception.

**P18 — Descriptors**
The descriptor protocol: an object with `__get__(self, obj, objtype)`, and optionally `__set__` and `__delete__`, placed in a class, controls attribute access on instances. **Data descriptors** (define `__set__`/`__delete__`) take precedence over the instance `__dict__`; **non-data descriptors** (only `__get__`) are shadowed by it.

- `property` is a data descriptor: its `__get__`/`__set__` call your fget/fset.
- `staticmethod`/`classmethod` are non-data descriptors: their `__get__` returns the plain function or a bound-to-class method.
- Plain **functions are descriptors too** — `func.__get__(obj, cls)` returns a bound method; that's how method binding actually works.

Custom descriptor example (validation, reusable across classes):

```python
class Positive:
    def __set_name__(self, owner, name): self._name = "_" + name
    def __get__(self, obj, objtype=None):
        return getattr(obj, self._name) if obj else self
    def __set__(self, obj, value):
        if value <= 0: raise ValueError("must be positive")
        setattr(obj, self._name, value)

class Account:
    balance = Positive()
```

**P19 — The import system**
`import a.b.c` first checks the `sys.modules` cache; on a miss, the **meta path finders** (built-in, frozen, then `PathFinder`) are asked for a **`ModuleSpec`**. A **finder** locates the module and returns the spec; a **loader** (referenced by the spec) creates the module object and executes its code in the module namespace (`spec.loader.exec_module`). `PathFinder` searches `sys.path` entries.

- **`sys.path`**: list of directories searched for top-level modules/packages; `PYTHONPATH` is an env var whose entries are prepended to it.
- **`__init__.py`**: marks a directory as a *regular package*; it runs on first import of the package and can define `__all__`, restructure the public API, etc.
- **Namespace packages** (PEP 420): directories *without* `__init__.py` still form a package — multiple directories with the same name across `sys.path` are merged into one namespace package (used for plugin splitting).
- **Absolute imports** (`from mypkg.utils import x`) name the full path from the root — preferred per PEP 8. **Relative imports** (`from . import x`, `from ..pkg import y`) resolve against the current package (`__package__`) and only work inside a package — running a file directly as a script breaks them (no package context).

**P20 — dataclasses vs attrs vs Pydantic**
`@dataclass` (stdlib) generates `__init__`, `__repr__`, `__eq__`, and optionally `__hash__`/ordering from annotated class attributes.

- **`field(default_factory=list)`** — avoids the mutable-default trap (a shared list across instances).
- **`__post_init__`** — runs after `__init__` for derived/computed fields; in `frozen=True` classes you must use `object.__setattr__(self, "x", ...)` there.
- **`frozen=True`** — blocks mutation (`FrozenInstanceError`) and makes instances hashable → usable as dict keys.
- **Inheritance**: fields accumulate base-class-first; a non-default field in a subclass after a defaulted base field raises `TypeError` (it would produce an invalid `__init__` signature).

```python
@dataclass(frozen=True)
class Point:
    x: float
    y: float

@dataclass
class Job:
    tags: list[str] = field(default_factory=list)
    def __post_init__(self):
        self.tags.append("queued")
```

**attrs** is the third-party predecessor with more features (validators, converters, `slots=True`, stricter optionality). **Pydantic** adds **runtime validation and parsing**: it converts/coerces incoming data (`"123"` → `123`), rejects invalid payloads with structured errors, serializes to/from JSON, and generates JSON Schema.

**Choose Pydantic** at trust boundaries — API request/response models, config/env loading, external messages — where data is untrusted and must be validated. **Choose dataclasses** for internal, already-trusted data where you want zero dependencies and zero validation overhead.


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

You are Judge A. Score ONLY chunk 5 (chunk5-dotnet-python), run 1, model_dir hetzner-glm-5.3. The reference file may cover more than this chunk; use only the parts for these questions. Score exactly these 40 question IDs, no others: DN1, DN2, DN3, DN4, DN5, DN6, DN7, DN8, DN9, DN10, DN11, DN12, DN13, DN14, DN15, DN16, DN17, DN18, DN19, DN20, P1, P2, P3, P4, P5, P6, P7, P8, P9, P10, P11, P12, P13, P14, P15, P16, P17, P18, P19, P20. Use chunk key "5" in the output JSON.