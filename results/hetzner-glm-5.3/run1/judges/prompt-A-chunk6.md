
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

# JavaScript + Bash + PowerShell Knowledge Test Suite — Answers

---

## Section 1: JavaScript / TypeScript (JS1–JS20)

### JS1 — Easy
**Answer:**
- `var`: function-scoped (or global), hoisted to the top of the enclosing function with initial value `undefined`, can be redeclared and reassigned. Attaches to the global object when declared at top level in scripts.
- `let`: block-scoped (`{}`), hoisted but not initialized — references before the declaration throw a `ReferenceError` (the "temporal dead zone", TDZ). Can be reassigned, not redeclared in the same scope.
- `const`: block-scoped, also in TDZ until declaration, must be initialized at declaration, the binding cannot be reassigned. Note that objects/arrays bound with `const` are still mutable — only the binding is immutable.

**Hoisting**: the JS engine processes declarations before executing code in a scope. `var` declarations and `function` declarations are hoisted and initialized (functions get their full value, `var` gets `undefined`). `let`/`const`/`class` are hoisted but uninitialized — accessing them before their declaration throws `ReferenceError` due to the TDZ.

### JS2 — Easy
**Answer:**
JavaScript runs on a single thread with an **event loop** that coordinates execution between:

- **Call stack**: LIFO stack of function frames being executed synchronously. JS can only do one thing at a time on the stack.
- **Macrotask queue** (task queue): contains tasks like `setTimeout`/`setInterval` callbacks, I/O, `setImmediate` (Node), MessageChannel, UI events.
- **Microtask queue**: contains Promise `.then`/`.catch`/`.finally` callbacks, `queueMicrotask`, and `MutationObserver` callbacks (browser).

Loop algorithm: when the call stack is empty, the event loop picks **one** macrotask, runs it to completion on the stack, then **drains the entire microtask queue** (any microtasks scheduled while draining also run before yielding). Then (in browsers) it may render, then pick the next macrotask. This is why microtasks can starve macrotasks if they keep enqueueing more microtasks.

```js
console.log('A');
setTimeout(() => console.log('B'), 0);
Promise.resolve().then(() => console.log('C'));
console.log('D');
// A, D, C, B — microtask (C) runs before macrotask (B)
```

### JS3 — Medium
**Answer:**
A **closure** is a function together with the lexical environment in which it was created — it "closes over" variables from its enclosing scope and can access them even after that scope has returned.

Practical example — a counter factory:
```js
function makeCounter() {
  let count = 0;
  return {
    inc: () => ++count,
    get: () => count,
  };
}
const c = makeCounter();
c.inc(); c.inc();
console.log(c.get()); // 2
```

**Classic `for` loop closure bug** (pre-`let`):
```js
for (var i = 0; i < 3; i++) {
  setTimeout(() => console.log(i), 0);
}
// Prints 3, 3, 3 — all closures share the same `i` (function-scoped var)
```

Fixes:
1. Use `let` (block-scoped — each iteration gets a fresh binding):
   ```js
   for (let i = 0; i < 3; i++) setTimeout(() => console.log(i), 0); // 0,1,2
   ```
2. IIFE to capture per iteration:
   ```js
   for (var i = 0; i < 3; i++) {
     (function (j) { setTimeout(() => console.log(j), 0); })(i);
   }
   ```
3. `.forEach` which gives each iteration its own parameter.

### JS4 — Medium
**Answer:**
A **Promise** represents an eventual value with states `pending → fulfilled | rejected`. You attach handlers via `.then(onFulfilled, onRejected)`, `.catch`, `.finally`.

**async/await** is syntactic sugar: an `async` function always returns a Promise; `await p` pauses execution until `p` settles, resuming with the fulfilled value or throwing the rejection reason.

**Error handling**:
- Promises: `.catch(err => ...)` or second argument to `.then`. Unhandled rejections emit `unhandledrejection`/`process.on('unhandledRejection')`.
- async/await: `try/catch` around `await`. A thrown error inside an `async` function rejects its returned Promise.

```js
async function load() {
  try {
    const res = await fetch(url);
    if (!res.ok) throw new Error(`HTTP ${res.status}`);
    return await res.json();
  } catch (err) {
    console.error(err);
    throw err;
  }
}
```

**`Promise.all(iter)`** — fulfills with an array of values once **all** fulfill; rejects as soon as **any one** rejects (fail-fast; other promises keep running but their results are discarded).

**`Promise.allSettled(iter)`** — always fulfills once **all** settle, with an array of `{status: 'fulfilled', value}` or `{status: 'rejected', reason}` objects. Use when you want every result regardless of individual failures.

Also: `Promise.race` (first to settle wins) and `Promise.any` (first fulfilled, rejects with `AggregateError` only if all reject).

### JS5 — Medium
**Answer:**
**`interface`**:
- Describes object shapes (and function/constructor signatures).
- Supports **declaration merging** — two `interface Foo` declarations in the same scope combine.
- Can `extends` other interfaces/classes.
- Preferred for public API shapes and for extensibility.

**`type`** (type alias):
- Can name *any* type — primitives, unions, intersections, tuples, mapped types, conditional types, template literal types.
- Cannot be re-opened / merged.
- Use for unions, tuples, complex type math.

Rule of thumb: use `interface` for object shapes that may be extended; use `type` for unions, intersections, and type manipulation.

**Discriminated unions** (tagged unions) — a union of object types that share a common literal "discriminant" property:
```ts
type Shape =
  | { kind: 'circle'; r: number }
  | { kind: 'square'; side: number }
  | { kind: 'rect'; w: number; h: number };

function area(s: Shape): number {
  switch (s.kind) {
    case 'circle': return Math.PI * s.r ** 2;
    case 'square': return s.side ** 2;
    case 'rect':   return s.w * s.h;
    default: {
      const _exhaustive: never = s; // exhaustiveness check
      return _exhaustive;
    }
  }
}
```
TypeScript narrows `s` inside each branch based on `s.kind`.

### JS6 — Medium
**Answer:**
Every JS object has an internal `[[Prototype]]` (accessible via `Object.getPrototypeOf(obj)` or the legacy `__proto__`). Property lookups walk the prototype chain until found or `null`.

**`Object.create(proto, props?)`** creates a new object whose `[[Prototype]]` is `proto`:
```js
const animal = { speak() { console.log(`${this.name} speaks`); } };
const dog = Object.create(animal);
dog.name = 'Rex';
dog.speak(); // Rex speaks
```

**ES6 classes** are syntactic sugar over prototype-based inheritance:
```js
class Animal {
  constructor(name) { this.name = name; }
  speak() { console.log(`${this.name} speaks`); }
}
class Dog extends Animal {
  bark() { console.log('woof'); }
}
```
Under the hood: `Dog.prototype.__proto__ === Animal.prototype`, instance methods live on `Class.prototype`, `static` methods live on the constructor itself, and `extends` wires up both the prototype chain of instances (for methods) and of constructors (for statics). `super(...)` calls the parent constructor, which must run before `this` is accessible in a derived constructor.

### JS7 — Hard
**Answer:**
`this` is determined at *call time* (for regular functions) by how the function is invoked, not where it was defined. The four binding rules in **priority order**:

1. **`new` binding** — `new Foo(...)` creates a fresh object, sets `this` to it, runs `Foo` with that `this`, and returns it (unless `Foo` returns a different object).
2. **Explicit binding** — `fn.call(ctx, ...)`, `fn.apply(ctx, args)`, `fn.bind(ctx)` force `this = ctx`.
3. **Implicit binding** — called as a method: `obj.fn()` → `this = obj`. Beware: `const f = obj.fn; f()` loses the binding.
4. **Default binding** — standalone call `fn()`. In strict mode `this = undefined`; in sloppy mode `this = globalThis`.

**Arrow functions** are an exception: they do *not* have their own `this`; they lexically capture `this` from the enclosing scope. `call`/`apply`/`bind` cannot change their `this`.

**`fn.bind(ctx, ...args)`** returns a new ("bound") function with `this` permanently pinned to `ctx` and optional partially applied `args`. **Re-binding a bound function has no effect on `this`** — calling `boundFn.bind(other)` or `boundFn.call(other)` still uses the original `ctx`. However `new boundFn(...)` ignores the bound `this` (rule 1 wins) and creates a new instance.

### JS8 — Hard
**Answer:**
**`WeakRef`** holds a weak reference to an object — the GC can still collect the target. `ref.deref()` returns the target or `undefined` if collected. Use sparingly; the spec intentionally gives no guarantees about *when* collection happens.

**`FinalizationRegistry`** lets you register a cleanup callback fired *sometime after* an object is garbage collected:
```js
const registry = new FinalizationRegistry((heldValue) => {
  console.log('cleaning up', heldValue);
});
registry.register(someObject, 'label', someObject);
```
Typical uses: releasing external resources (file handles, WASM memory) tied to JS objects, cache invalidation. Do not rely on finalizers for correctness — they may never run (e.g., at process exit).

**`WeakMap` / `WeakSet`**: keys/values must be objects (or, since ES2023, non-registered Symbols) because the implementation uses the key's identity and holds it *weakly* — if the key is otherwise unreachable, the entry is eligible for GC. Primitives like numbers have no identity ("is 42 still reachable?" makes no sense), so they can't be weak keys. This makes `WeakMap` perfect for attaching private data to objects without preventing their collection. Unlike `Map`, `WeakMap` is not enumerable and has no `.size` — that would expose GC timing.

### JS9 — Hard
**Answer:**
V8 uses a tiered pipeline: **Ignition** (bytecode interpreter) → **Sparkplug** (baseline JIT) → **Maglev** (mid-tier) → **TurboFan** (optimizing JIT). Hot functions are recompiled with speculative optimizations based on observed types.

**Hidden classes (Maps/Shapes)**: V8 assigns each object a hidden class describing its property layout (offsets). Objects created with the same sequence of property additions share a hidden class, enabling O(1) field access. *Tip: initialize all properties in the constructor in the same order — don't add/delete properties later.*

**Inline caches (ICs)**: at each property-access site, V8 caches the hidden class(es) it has seen and the offset for that class. Monomorphic sites (one class) are fastest; polymorphic (2–4 classes) still fast; **megamorphic** (>4) fall back to generic lookup.

**Deoptimization ("deopt")**: when a speculatively optimized assumption fails, TurboFan bails out to the interpreter and re-profiles. Common causes:
- Changing an object's shape after the fact (adding/deleting properties, changing types).
- Mixing types into a function that V8 had specialized for one type (e.g., sometimes passing an int, sometimes a string).
- Mutating array element kinds (e.g., turning a packed SMI array into a holey/double/tagged array).
- `arguments` leakage, `with`, `eval`, non-strict `delete`.
- Using `try/catch` (historically deopt-triggering, now mostly fine with TurboFan).

Write "monomorphic, type-stable, shape-stable" code; prefer `class`es and avoid late property additions.

### JS10 — Medium
**Answer:**
**Tree-shaking** is dead-code elimination performed by a bundler (Rollup, webpack, esbuild) that statically analyzes imports/exports and drops unused exports from the output bundle.

It works with **ES modules** because `import`/`export` is **static** — the set of imports is known at parse time without executing the code. The bundler can build an import graph, mark used exports as "live", and drop the rest. Pure-function annotations (`/*#__PURE__*/`) and `"sideEffects": false` in `package.json` help the bundler remove entire modules that would otherwise be retained for side effects.

**CommonJS** uses `require()` and `module.exports`, which are *dynamic*: `require` is a normal function call that can appear anywhere (inside conditions, inside functions), be computed (`require(name)`), and `module.exports` can be mutated arbitrarily at runtime. The bundler cannot statically determine which properties of `module.exports` are used, so it must conservatively keep everything. That's why CJS modules generally can't be tree-shaken — bundlers include the whole module even if you only use one export.

### JS11 — Easy
**Answer:**
- **`undefined`**: a variable has been declared but not assigned, a missing function argument, a missing object property, or the default return value of a function.
- **`null`**: an intentional "no value" assigned by the programmer.

**Equality**:
- `==` (loose): `null == undefined` is `true`, and they equal *only* each other (not `0`, `''`, `false`). `null == 0` is `false`.
- `===` (strict): `null === undefined` is `false` — different types.

**Nullish coalescing `??`**: returns the right operand only if the left is `null` or `undefined`. Unlike `||`, it does *not* fall through for other falsy values like `0`, `''`, `false`.
```js
const port = input ?? 8080; // keeps 0 if input === 0
```

**Optional chaining `?.`**: short-circuits to `undefined` if the value before it is `null`/`undefined`, otherwise continues the access:
```js
user?.profile?.name        // safe property access
arr?.[0]                   // safe index
fn?.()                     // safe call
```
Combine with `??` for safe defaults: `user?.name ?? 'anon'`.

### JS12 — Easy
**Answer:**
All three are non-mutating higher-order array methods:

- **`arr.map(fn)`** — returns a new array of the same length with each element replaced by `fn(el, i, arr)`.
  ```js
  [1,2,3].map(x => x * 2); // [2,4,6]
  ```

- **`arr.filter(fn)`** — returns a new array containing elements for which `fn` returns truthy.
  ```js
  [1,2,3,4].filter(x => x % 2 === 0); // [2,4]
  ```

- **`arr.reduce(fn, init?)`** — folds the array into a single value. `fn(acc, el, i, arr)` is called for each element, and its return value becomes the next `acc`. If `init` is provided, iteration starts at index 0 with `acc = init`; if omitted, `acc` starts as `arr[0]` and iteration starts at index 1 (and throws on an empty array with no init). **Always pass an initial value** — it's clearer and prevents the empty-array trap.
  ```js
  [1,2,3,4].reduce((acc, x) => acc + x, 0); // 10
  ```

- **`arr.flatMap(fn)`** — equivalent to `arr.map(fn).flat(1)`: map each element to an array (or single value) then flatten one level. Useful when a mapping may produce zero, one, or many outputs per input:
  ```js
  ['hi there', 'yo'].flatMap(s => s.split(' ')); // ['hi','there','yo']
  ```

### JS13 — Easy
**Answer:**
**Template literals** are strings enclosed in backticks that support multi-line content and `${expression}` interpolation:
```js
const name = 'world';
const msg = `hello, ${name}!
next line`;
```

**Tagged templates** let you intercept the parts of a template literal with a function:
```js
tag`Hello, ${name}! You have ${count} messages.`
```
The tag is called as `tag(strings, ...values)` where `strings` is an array of the raw string segments with a `.raw` property and `values` are the interpolated expressions.

HTML-escaping example:
```js
const esc = (s) => String(s).replace(/[&<>"']/g, c => ({
  '&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'
}[c]));

function html(strings, ...values) {
  return strings.reduce(
    (out, s, i) => out + s + (i < values.length ? esc(values[i]) : ''),
    ''
  );
}
const user = '<script>alert(1)</script>';
html`<p>Hi ${user}</p>`; // "<p>Hi &lt;script&gt;alert(1)&lt;/script&gt;</p>"
```
Libraries such as `lit-html` and the `sql` tag in `postgres.js` use this pattern for safe, composable templating.

### JS14 — Easy
**Answer:**
**Destructuring** unpacks values from arrays or properties from objects into distinct bindings.

**Object destructuring**:
```js
const user = { id: 1, name: 'Ada', role: 'admin' };
const { name, role } = user;
const { name: userName } = user;          // rename
const { missing = 'default' } = user;     // default
const { name, ...rest } = user;           // rest → { id:1, role:'admin' }
```

**Array destructuring** (positional):
```js
const [a, b, , d] = [1, 2, 3, 4];  // a=1, b=2, d=4 (hole skipped)
const [head, ...tail] = [1, 2, 3]; // head=1, tail=[2,3]
const [x = 10] = [];               // x=10
```

**In function parameters**:
```js
function greet({ name, greeting = 'hi' } = {}) { /* ... */ }
```

**Rest `...`** in destructuring collects the remaining elements/properties into a new array/object. In function parameter lists (`function f(...args)`), it gathers remaining arguments into an array. The same `...` token is also the **spread** operator in value position (e.g., `[...a, ...b]`, `{...a, ...b}`, `fn(...args)`).

### JS15 — Easy
**Answer:**
- **`for (const k in obj)`** iterates over **enumerable string-keyed properties** of an object, including those inherited via the prototype chain. It yields *keys* (strings — even for arrays, indices are strings).
- **`for (const v of iterable)`** iterates over values produced by an *iterable* (anything with a `Symbol.iterator` method) — arrays, strings, `Map`, `Set`, `NodeList`, generators, etc. It yields *values*.

```js
const arr = ['a','b','c'];
arr.extra = 'x';
for (const k in arr) console.log(k);  // '0','1','2','extra' (+ any inherited enumerable)
for (const v of arr) console.log(v);  // 'a','b','c'
```

**Avoid `for...in` on arrays** because:
1. It iterates indices as strings and may visit them in any order (specified for integer-indexed properties but implementation details still bite).
2. It picks up inherited and non-index enumerable properties (like polyfills added to `Array.prototype`, or your own `.extra`).
3. It's slower than index loops / `for...of`.

Use `for...of`, `arr.forEach`, or a classical `for (let i = 0; i < arr.length; i++)` for arrays. `for...in` is for plain objects when you need keys (and even then, `Object.keys/entries` is usually clearer).

### JS16 — Medium
**Answer:**
**Generics** let types and functions be parameterized by other types.
```ts
function identity<T>(x: T): T { return x; }
const n = identity<number>(42); // T inferred as number if omitted
```

**Generic constraints** (`extends`) restrict what a type parameter can be:
```ts
function getLength<T extends { length: number }>(x: T): number {
  return x.length;
}
getLength('abc');   // ok, string has length
getLength([1,2]);   // ok
// getLength(42);   // error
```

**Conditional types** (`T extends U ? X : Y`) pick between two types based on assignability. Over a naked type parameter they *distribute* over unions:
```ts
type NonNull<T> = T extends null | undefined ? never : T;
type A = NonNull<string | null>; // string
```

**`infer`** introduces a new type variable inside a conditional type's `extends` clause, letting you extract a piece of another type:
```ts
type ReturnType<F> = F extends (...args: any[]) => infer R ? R : never;
type R = ReturnType<() => string>; // string

type ElementOf<T> = T extends (infer U)[] ? U : never;
type E = ElementOf<number[]>; // number

type Awaited2<T> = T extends Promise<infer U> ? Awaited2<U> : T;
```

Combined, these enable the utility types shipped with TypeScript (`ReturnType`, `Parameters`, `InstanceType`, `Awaited`, etc.).

### JS17 — Medium
**Answer:**
JavaScript has two main module systems:

**CommonJS (CJS)** — Node's original system:
```js
const fs = require('fs');
module.exports = { foo };
```
- Loaded synchronously and dynamically (`require` is a function call).
- Each file has `module`, `exports`, `require`, `__dirname`, `__filename` injected.
- `module.exports` is a mutable object; imports are references to it at require time (but primitive re-exports are copied).

**ES Modules (ESM)** — the standard:
```js
import fs from 'node:fs';
export function foo() {}
export default value;
```
- Static syntax — `import`/`export` must be at the top level (top-level `await` is allowed).
- Asynchronous loading/linking; imports are *live bindings* (views into the exporter's scope — if the exporter changes `export let x`, importers see the new value).
- `this` at top level is `undefined`, no `__dirname`/`__filename` (use `import.meta.url` + `fileURLToPath`).

**Node's resolution** depends on whether a file is treated as CJS or ESM:
- `.cjs` → CJS; `.mjs` → ESM.
- `.js` → depends on the nearest `package.json`'s `"type"` field: `"type": "module"` makes `.js` be ESM, otherwise it's CJS (default).
- ESM can `import` CJS (it's wrapped — default export is `module.exports`, named exports are a best-effort static analysis).
- CJS can load ESM only asynchronously via `await import('...')` (or, recent Node versions, synchronous `require()` of ESM if fully synchronous).

`"type": "module"` in `package.json` flips the default interpretation of `.js` files in that package to ESM.

### JS18 — Hard
**Answer:**
TypeScript uses a **structural type system**: two types are compatible if their *shapes* are compatible, regardless of nominal identity. If `A` has all members that `B` requires (with compatible types), `A` is assignable to `B`.
```ts
interface Point { x: number; y: number }
const p = { x: 1, y: 2, z: 3 };
const q: Point = p; // OK — extra z is allowed for variables
```

**Excess property checks**: when you assign an **object literal** *directly* to a typed slot (variable declaration with annotation, function argument, return position), TS additionally flags properties that aren't in the target type:
```ts
const q: Point = { x: 1, y: 2, z: 3 }; // Error: 'z' does not exist on 'Point'
```
Assigning through an intermediate variable bypasses the check (normal structural rules apply). This is a heuristic to catch typos, not a soundness rule.

**`extends` vs `satisfies`**:
- `extends` (in conditional types, `interface ... extends`, generic constraints) checks assignability and either narrows or constrains.
- **`satisfies`** (TS 4.9+) verifies that an expression matches a type **without widening or changing the inferred type** of the expression. It's ideal when you want both *validation* and *precise inference*:
  ```ts
  const palette = {
    red: [255, 0, 0],
    green: '#00ff00',
  } satisfies Record<string, [number, number, number] | string>;
  // palette.red is inferred as [number, number, number] (tuple), not string|tuple
  ```

**Variance annotations (TS 4.7+)**: `in` / `out` / `in out` let you explicitly declare a generic parameter as contravariant / covariant / invariant, primarily as an optimization hint and to catch variance mistakes:
```ts
interface Getter<out T> { get(): T }           // covariant
interface Setter<in T>  { set(x: T): void }    // contravariant
interface Box<in out T> { value: T }           // invariant
```
TypeScript infers variance automatically; annotations are checked against inferred variance and help readability plus type-checker performance.

### JS19 — Hard
**Answer:**
**`Proxy`** wraps a target object with a handler containing *traps* that intercept fundamental operations:
```js
const p = new Proxy(target, {
  get(t, prop, recv)        { /* property read */ },
  set(t, prop, val, recv)   { /* property write; return true */ },
  has(t, prop)              { /* `prop in p` */ },
  deleteProperty(t, prop)   { /* `delete p.prop` */ },
  apply(t, thisArg, args)   { /* function call: p(...) */ },
  construct(t, args, newT)  { /* `new p(...)` */ },
  ownKeys, getOwnPropertyDescriptor, defineProperty,
  getPrototypeOf, setPrototypeOf, isExtensible, preventExtensions,
});
```

**`Reflect`** is a built-in object that exposes the default implementations of those same operations as functions (`Reflect.get`, `Reflect.set`, `Reflect.has`, `Reflect.apply`, `Reflect.construct`, etc.). Inside a trap you typically forward to `Reflect` to preserve correct semantics (including the `receiver` for getters/setters).

**Example — validating setter + logging**:
```js
function observable(obj, onChange) {
  return new Proxy(obj, {
    get(t, p, r) {
      const v = Reflect.get(t, p, r);
      return typeof v === 'object' && v !== null ? observable(v, onChange) : v;
    },
    set(t, p, v, r) {
      if (p === 'age' && typeof v !== 'number') {
        throw new TypeError('age must be a number');
      }
      const ok = Reflect.set(t, p, v, r);
      if (ok) onChange(p, v);
      return ok;
    },
  });
}

const user = observable({ name: 'Ada', age: 30 }, (k, v) =>
  console.log(`${String(k)} = ${v}`));
user.age = 31; // logs "age = 31"
```
This is exactly the pattern used by reactive frameworks (Vue 3 `reactive`, MobX, Immer).

### JS20 — Hard
**Answer:**
**`SharedArrayBuffer`** is a raw byte buffer whose underlying memory can be *shared* between the main thread and Web Workers (or Worker threads in Node). You post it with `worker.postMessage(sab)`; both sides wrap it in a typed array (`Int32Array`, `BigInt64Array`, etc.) to read/write the same physical memory.

Because it allows true concurrent access, the browser requires cross-origin isolation (`COOP: same-origin` + `COEP: require-corp` headers) to enable it, due to Spectre mitigations.

**`Atomics`** provides atomic, race-free operations on integer-typed views of a `SharedArrayBuffer`:
- `Atomics.load/store` — atomic read/write.
- `Atomics.add/sub/and/or/xor` — atomic RMW, returns previous value.
- `Atomics.compareExchange(ta, i, expected, replacement)` — CAS.
- `Atomics.exchange` — atomic swap.

**Ordering**: Atomics operations are **sequentially consistent** — all agents observe a single total order of atomic ops, and non-atomic accesses cannot be reordered across them. Non-atomic accesses to shared memory have no ordering guarantees and can produce "racy" values; you should synchronize via atomics.

**`Atomics.wait` / `Atomics.notify`** implement a futex-like blocking primitive:
- `Atomics.wait(i32, index, expectedValue, timeoutMs?)` — if `i32[index] === expectedValue`, the calling agent blocks until notified, times out, or the value changes. Returns `'ok' | 'timed-out' | 'not-equal'`. Only allowed on worker threads (not the main browser thread; `Atomics.waitAsync` is the non-blocking variant).
- `Atomics.notify(i32, index, count)` — wakes up to `count` waiters parked on that index.

Typical pattern — mutex/condition variable:
```js
// writer
Atomics.store(i32, 0, 1);
Atomics.notify(i32, 0, 1);

// reader (worker)
if (Atomics.load(i32, 0) === 0) {
  Atomics.wait(i32, 0, 0);
}
// proceed
```
Use cases: high-performance parallel compute, WASM threading (pthreads compile down to this), ring buffers between worker and main thread, lock-free data structures.

---

## Section 2: Bash (B1–B20)

### B1 — Easy
**Answer:**
Inside a script/function that receives positional parameters:

- **`$@`** (unquoted): expands to all positional parameters subject to word splitting and glob expansion — equivalent to `$1 $2 $3 ...`.
- **`$*`** (unquoted): the same.
- **`"$@"`**: expands to *separate, individually quoted* words: `"$1" "$2" "$3" ...`. Each parameter stays intact even if it contains spaces or glob characters. **This is almost always what you want** when forwarding arguments.
- **`"$*"`**: expands to a **single** string with all parameters joined by the first character of `IFS` (default: space): `"$1c$2c$3"`. Use only when you want a single concatenated string.

```bash
set -- 'one two' 'three'
printf '[%s]\n' "$@"   # [one two] [three]
printf '[%s]\n' "$*"   # [one two three]
```

Rule: forward with `cmd "$@"`, never `cmd $@` or `cmd "$*"`.

### B2 — Easy
**Answer:**
`set -euo pipefail` is the canonical "strict mode" prelude:

- **`-e`** (`errexit`): exit the script immediately if any simple command returns a non-zero status (with some exceptions: commands in `if`/`while`/`until` conditions, the left side of `&&`/`||`, commands prefixed with `!`, and the last command in a pipeline without `pipefail`).
- **`-u`** (`nounset`): treat references to unset variables and parameters as an error and exit (except `$@` and `$*` when empty). Forces you to declare variables or provide defaults (`${var:-}`).
- **`-o pipefail`**: change the exit status of a pipeline so that it is the exit status of the rightmost command that failed (or zero if all succeeded). Without it, `false | true` has exit status 0, hiding the failure of `false`.

Often combined with `IFS=$'\n\t'` and `set -x` (for debugging). Know the gotchas: `-e` doesn't trigger inside command substitution used in assignments (`x=$(might_fail)` — check `$?` explicitly), and doesn't propagate into subshells unless you also set `-E` for `ERR` traps.

### B3 — Medium
**Answer:**
**`$(command)` vs \`command\`** — both perform *command substitution* (run `command`, capture its stdout, strip trailing newlines, substitute into the surrounding context):
- `$(...)` is POSIX, nests cleanly (`$(a $(b) c)`), quotes naturally, and is the preferred form.
- Backticks are legacy: nesting requires escaping (`` `a \`b\` c` ``), and backslash rules inside are surprising. Avoid in new code.

**`$(( expression ))` vs `expr`** — integer arithmetic:
- `$((...))` is a bash/POSIX *arithmetic expansion*. It's a shell built-in, so no fork, supports C-like operators (`+ - * / % ** & | ^ << >> && || ?: =`), ignores `$` on variable names, and the result is substituted in place:
  ```bash
  i=5
  echo $(( i * 2 + 1 ))   # 11
  ```
- `expr` is an external program inherited from System V Unix. It requires *space-separated* tokens and escaping of shell metacharacters (`expr 5 \* 2`). Forks a process per call, limited to integers, and is slower. Only use for POSIX sh portability when `$((...))` isn't available (which is essentially never in bash).

Also relevant: `((...))` is a *command* form for arithmetic (exit status, use in `if`/`while`), and `let` does the same.

### B4 — Medium
**Answer:**
**Process substitution** `<(cmd)` (and `>(cmd)`) makes a command's stdout (or stdin) appear as a filename (`/dev/fd/63` on Linux) that other commands can open. This is useful when a program expects a file path but you have the data as a command output, and you don't want to write a temp file.

Under the hood bash sets up a pipe and substitutes the `/dev/fd/N` path of the reading end. It's a bash/ksh/zsh feature — not POSIX.

Classic use with `diff` to compare the output of two commands without temp files:
```bash
diff <(sort fileA | uniq) <(sort fileB | uniq)
```
Other examples:
```bash
# Compare directory listings
diff <(ls dir1) <(ls dir2)

# Feed multiple command outputs to a program
paste <(cut -f1 a.tsv) <(cut -f2 b.tsv)

# Tee stdout to a filter while still writing to a file
some_cmd > >(gzip > out.log.gz)
```
Note that process substitution has no cleanly observable exit status of the substituted command (check `wait`, `PIPESTATUS`, or use a fifo if you need it).

### B5 — Easy (actually Medium per source)
**Answer:**
Use a `for` loop over a glob directly, or `find ... -print0 | xargs -0`, or `while read -d ''`. Never iterate the output of `ls`.

```bash
# Safe: glob directly (bash handles any filename)
shopt -s nullglob    # empty glob → no iterations, not a literal '*'
for f in ./*.log; do
  process "$f"       # always quote the expansion
done
```

For recursive traversal with NUL separation:
```bash
find . -type f -name '*.log' -print0 |
  while IFS= read -r -d '' f; do
    process "$f"
  done
```

Or with `xargs`:
```bash
find . -type f -name '*.log' -print0 | xargs -0 -n1 process
```

**Why `for f in $(ls)` is broken**:
1. `ls` prints filenames separated by newlines (or spaces); the unquoted `$(ls)` is split by bash on `$IFS` (spaces, tabs, newlines by default). A filename `hello world.txt` becomes two words `hello` and `world.txt`.
2. The shell then *glob-expands* each word, so a filename containing `*` turns into whatever matches in the current directory.
3. Newlines in filenames (legal on Unix!) break the output even without word splitting.
4. `ls` may colorize or localize output, further corrupting things.

ShellCheck rule SC2045 flags this for exactly this reason. Always iterate globs or `find -print0`.

### B6 — Medium
**Answer:**
- **Here document** `<<EOF` redirects a block of literal text as stdin to a command. The block ends at a line containing exactly the delimiter (here `EOF`). Parameter expansion, command substitution, and arithmetic expansion happen inside unless you **quote the delimiter** (`<<'EOF'`), which turns off all expansions — useful for embedding scripts verbatim.
  ```bash
  cat <<EOF
  Hello, $USER — date is $(date +%F)
  EOF
  ```

- **Here string** `<<<` passes a single word/string as stdin, with a trailing newline appended:
  ```bash
  grep foo <<< "$text"
  bc <<< "2+2"
  ```

- **`<<-EOF`** is a heredoc variant that **strips leading tab characters** (only tabs, not spaces) from each line, including the closing delimiter. This lets you indent the heredoc with the surrounding code without breaking the terminator match:
  ```bash
  if true; then
  	cat <<-EOF
  		line 1
  		line 2
  	EOF
  fi
  ```
  Note: tabs only — if your editor expands tabs to spaces, the stripping won't happen. Some teams use `cat <<-EOF` with `sed 's/^ *//'` or `printf` to avoid the tab requirement.

### B7 — Hard
**Answer:**
Redirections are processed **left to right**, and `2>&1` means "make fd 2 a duplicate of whatever fd 1 currently points to" — a **snapshot**, not a live link.

- **`cmd > file 2>&1`**
  1. `> file` — fd 1 is redirected to `file`.
  2. `2>&1` — fd 2 is duplicated from fd 1, which now points to `file`.
  Result: both stdout and stderr go to `file`. This is the idiomatic "capture everything" form.

- **`cmd 2>&1 > file`**
  1. `2>&1` — fd 2 is duplicated from fd 1, which (at this point) still points to the terminal/parent stdout.
  2. `> file` — fd 1 is *then* redirected to `file`. fd 2 is unaffected; it still points to the original terminal.
  Result: stdout goes to `file`, stderr goes to the terminal. Almost never what you want.

- **`cmd &> file`** (bash extension; also `&>>` for append) is shorthand for `> file 2>&1` — both fds to `file`. POSIX-portable equivalent is `> file 2>&1`.

The difference in the first two comes from the fact that `2>&1` copies the *current* target of fd 1 at the moment of evaluation, not a reference to "whatever fd 1 will be later".

### B8 — Hard
**Answer:**
```bash
#!/usr/bin/env bash
set -euo pipefail

LOCK_DIR="/tmp/myscript.lock.d"

cleanup() {
  rmdir "$LOCK_DIR" 2>/dev/null || true
}

acquire_lock() {
  # mkdir is atomic on POSIX filesystems: it either creates the dir
  # or fails with EEXIST — no race between "check" and "create".
  if ! mkdir "$LOCK_DIR" 2>/dev/null; then
    echo "Another instance is running (lock: $LOCK_DIR)" >&2
    exit 1
  fi
  # Ensure we always clean up, even on normal exit, errors, or signals.
  trap cleanup EXIT
  trap 'trap - EXIT; cleanup; exit 130' INT
  trap 'trap - EXIT; cleanup; exit 143' TERM
  # Optional: record the PID for debugging and stale-lock detection.
  echo "$$" > "$LOCK_DIR/pid"
}

acquire_lock
# ... critical section ...
```

**Why `mkdir` instead of a regular file?** Creating a file then writing to it is a two-step "test and set": `[ -f lock ] || touch lock` has a TOCTOU race — two processes can both see "no lock" and both `touch`. `mkdir` is a **single atomic syscall** that either succeeds (you own the lock) or fails with `EEXIST` (someone else has it). No race. On NFS, older lockfile tricks (`ln`, `O_EXCL` open) were flaky; `mkdir` is reliable on any POSIX-compliant filesystem.

For more robust locking on Linux, `flock(1)` is even better (auto-release on process death, no stale locks):
```bash
exec 9>/var/lock/myscript.lock
flock -n 9 || { echo "already running" >&2; exit 1; }
```

Stale-lock handling for `mkdir` locks usually reads the stored PID and checks if that process is still alive (`kill -0 "$pid"`); if not, remove and retry (with another race window, so add a randomized sleep).

### B9 — Easy
**Answer:**
- **Single quotes `'...'`** — absolutely literal. No expansion of anything, not even `\`. You cannot include a `'` inside. Use for fixed strings.
- **Double quotes `"..."`** — preserve spaces and most metacharacters but **do** perform: parameter expansion (`$var`, `${var}`), command substitution (`$(...)`), arithmetic expansion (`$((...))`), and backslash escapes for `$`, `` ` ``, `"`, `\`, and newline. Globs are *not* expanded. Prefer this when interpolating variables.
- **No quotes** — the value is subject to *word splitting* on `$IFS` and *pathname (glob) expansion*. Useful for intentional splitting; a bug source otherwise.

```bash
name='Ada Lovelace'
files='*.txt'

echo '$name $files'  # $name $files         (literal)
echo "$name $files"  # Ada Lovelace *.txt    (expanded, no split/glob)
echo $name $files    # Ada Lovelace a.txt b.txt ...  (split + glob)
```
Rule of thumb: quote everything unless you have a concrete reason not to.

### B10 — Easy
**Answer:**
Use the `test` operators (either `[ ... ]` or `[[ ... ]]`):

```bash
[[ -e path ]]    # exists (any type)
[[ -f path ]]    # regular file
[[ -d path ]]    # directory
[[ -L path ]]    # symlink
[[ -r path ]]    # readable
[[ -w path ]]    # writable
[[ -x path ]]    # executable
[[ -s path ]]    # exists and non-empty
```
```bash
if [[ -f "$file" && -r "$file" ]]; then
  echo "readable regular file"
fi
```

**`[ ]` (single bracket / `test`)**:
- POSIX built-in (actually a command — `/usr/bin/[` exists).
- Arguments are subject to word splitting and globbing, so you **must quote variables** (`[ -f "$file" ]`) or you'll get errors when they're empty or contain spaces.
- Uses `-a`, `-o`, `=` for and/or/equality. `<` and `>` inside need escaping.

**`[[ ]]` (double bracket, bash/ksh/zsh extension)**:
- A shell *keyword*, not a command — parsed specially.
- No word splitting or glob expansion on variables, so `[[ -f $file ]]` is safe even unquoted.
- Supports `&&`, `||`, `<`, `>`, parentheses for grouping.
- Adds `==` with pattern matching (`[[ $x == *.log ]]`) and `=~` with regex (`[[ $x =~ ^[0-9]+$ ]]`).
- Not POSIX — use `[ ]` only if you need `sh` portability.

In bash scripts, prefer `[[ ]]`.

### B11 — Easy
**Answer:**
- **`$?`** — exit status of the *most recently completed foreground command/pipeline*. Use after a call to branch on success/failure or to save the code:
  ```bash
  some_cmd; rc=$?
  if [[ $rc -ne 0 ]]; then ...; fi
  ```
- **`$$`** — PID of the *current shell* (fixed across subshells too — it's the parent shell's PID). Used for per-run temp files: `tmp="/tmp/foo.$$"`.
- **`$!`** — PID of the *most recently backgrounded* command (`cmd &`). Use to `wait` on or `kill` a specific background job:
  ```bash
  long_task &
  pid=$!
  trap 'kill $pid 2>/dev/null' EXIT
  wait $pid
  ```
- **`$#`** — number of positional parameters currently set. Use to validate CLI usage:
  ```bash
  if (( $# < 2 )); then
    echo "usage: $0 <src> <dst>" >&2
    exit 2
  fi
  ```

Bonus: `$0` is the script name, `$-` is current shell option flags, `$_` is the last argument of the previous command.

### B12 — Easy
**Answer:**
Two equivalent syntaxes for defining a function:

```bash
# POSIX form (portable)
greet() {
  echo "hello, $1"
}

# bash/ksh "function" keyword form (not POSIX)
function greet {
  echo "hello, $1"
}
```
The combined `function greet() { ... }` form works in bash but isn't portable. Prefer the POSIX `name()` form in scripts that may run under `sh`, and use `local` for variables inside functions to avoid polluting the caller's scope.

**Difference**: functionally identical in bash. The `function` keyword is a ksh-ism retained for compatibility; with it you can omit `()`. Some very old shells parse them slightly differently, but you won't encounter them in practice.

**Returning values**: bash functions can only *return an exit status* (0–255) via `return N`. To "return" data, you have two options:
1. **Print to stdout and capture with command substitution**:
   ```bash
   add() { echo $(( $1 + $2 )); }
   sum=$(add 2 3)   # 5
   ```
2. **Write to a caller-supplied variable name** (`declare -n` nameref, bash 4.3+):
   ```bash
   add() { local -n out=$3; out=$(( $1 + $2 )); }
   add 2 3 result
   echo "$result"   # 5
   ```

Call: `greet "world"` (no parentheses, positional args like any command). Inside: `$1`, `$2`, ..., `$@`, `$#` refer to the function's arguments. `return` (without args) returns the exit status of the last command.

### B13 — Easy
**Answer:**
**`PATH`** is a colon-separated list of directories the shell searches, in order, for external commands:
```
/usr/local/bin:/usr/bin:/bin:/usr/sbin
```
When you type `ls`, bash walks `PATH` left to right, picking the first executable match (and caching the result in its hash table). The current directory is **not** on `PATH` by default, and you shouldn't add it for security reasons.

**How bash resolves `name`**:
1. **Aliases** (if expanded and interactive).
2. **Keywords** (`if`, `while`, ...).
3. **Functions** defined in the current shell.
4. **Built-ins** (like `cd`, `echo`, `export`, `read`, `pwd`, `test`, `printf`). These are implemented inside the shell — no fork/exec.
5. **Hashed commands** (previously resolved external commands).
6. **PATH lookup** — fork/exec an external program.

**Builtin vs external** matters because:
- Builtins are faster (no process creation) and can affect the current shell (`cd`, `export`, `read`). External commands run in a child process and can't change the parent's environment.
- Some names exist both as a builtin and an external (`echo`, `test`, `printf`, `[`), with subtly different flags.

**Check what bash will run**:
```bash
type -a ls        # shows all matches in resolution order
type cd           # → "cd is a shell builtin"
command -v ls     # → "/usr/bin/ls" (or alias/function name)
which ls          # external program; less reliable than `type`
hash              # show the hashed-command table
```
Use `type -a` — it's the bash-aware answer.

### B14 — Medium
**Answer:**
`trap` installs a handler for a signal or a pseudo-signal. Syntax:
```bash
trap 'handler_code' SIG1 SIG2 ...
trap - SIG              # reset to default
trap '' SIG             # ignore
trap -p                 # list installed traps
```

Common pseudo-signals:
- **`EXIT`** — runs when the shell (or function, if `local` set) terminates, from any path: normal exit, `exit` call, or uncaught signal. Ideal for cleanup (temp files, locks).
- **`ERR`** — runs whenever a command returns non-zero under `set -e`/`-E`. Not inherited by functions/subshells unless `set -E` (`errtrace`).
- **`INT`** — SIGINT (Ctrl-C).
- **`TERM`** — SIGTERM (default `kill`).
- **`HUP`** — SIGHUP (terminal closed, daemon reload).
- **`DEBUG`**, **`RETURN`** — for tracing.

Typical cleanup pattern:
```bash
tmp=$(mktemp -d)
cleanup() { rm -rf "$tmp"; }
trap cleanup EXIT
trap 'echo interrupted >&2; exit 130' INT TERM
```
Setting `EXIT` alone is often enough because a signal that kills the script still fires `EXIT` — but explicit `INT`/`TERM` handlers let you exit with the conventional `128 + signum` status and perhaps log extra info.

**Multiple-signal ordering**: bash processes signals *synchronously* between commands. If multiple signals arrive while a command is running, they're queued and delivered one-per-iteration in an implementation-defined order; most commonly SIGINT is handled first. SIGKILL (9) and SIGSTOP (19) **cannot be trapped** — the kernel kills/stops the process immediately. For reliable ordering, rely only on the single-signal case and write handlers to be idempotent.

### B15 — Medium
**Answer:**
**Command substitution** (`$(...)`) runs a command and textually substitutes its output, subject to word splitting and globbing. It's fine for small, bounded output but fails on long arg lists (`E2BIG`) and on filenames with spaces/newlines.

**`xargs`** reads items from stdin and constructs command lines from them, respecting the system's `ARG_MAX`:
```bash
echo a b c | xargs echo   # echo a b c
```
By default `xargs` splits on whitespace and interprets quotes/backslashes — dangerous for filenames.

**Safe filename handling**: use NUL as the separator. `find -print0` emits paths separated by NUL (which can't appear in filenames); `xargs -0` reads them:
```bash
find . -type f -name '*.log' -print0 | xargs -0 rm -v --
```
Other useful flags:
- `-n N` — at most `N` args per command line (controls batching).
- `-I {}` — replace-string form, one invocation per item: `xargs -0 -I{} mv {} archive/`.
- `-r` (`--no-run-if-empty`) — don't run the command at all if stdin is empty (GNU xargs default varies).
- `--` — end-of-options for the target command.

**`xargs -P N`** runs up to `N` commands in **parallel**. Combined with `find -print0` and a per-file processing step this gives trivial fan-out:
```bash
find . -type f -name '*.log' -print0 |
  xargs -0 -n1 -P "$(nproc)" gzip -9
```
Caveats: output from parallel jobs can interleave (use `--line-buffered` or per-job log files). Error propagation is limited — `xargs` exits non-zero if any child failed, but doesn't stop siblings (unless you also pass `-P1` or write your own orchestration).

### B16 — Medium
**Answer:**
**Indexed arrays** (default, integer keys):
```bash
arr=(foo bar baz)           # declare + init
arr[3]="qux"                # assign at index
arr+=(more items)           # append
echo "${arr[0]}"            # 'foo'
echo "${arr[@]}"            # all elements as separate words (prefer "${arr[@]}")
echo "${#arr[@]}"           # length (4 then 6)
for v in "${arr[@]}"; do    # iterate values
  echo "$v"
done
for i in "${!arr[@]}"; do   # iterate indices
  echo "$i -> ${arr[$i]}"
done
unset 'arr[2]'              # delete index (leaves a hole)
```

**Associative arrays** (bash 4+, must be declared):
```bash
declare -A map              # REQUIRED
map[alice]=30
map[bob]=25
map+=( [carol]=40 [dave]=35 )

echo "${map[alice]}"        # 30
echo "${#map[@]}"           # number of entries
for k in "${!map[@]}"; do   # iterate keys (unordered!)
  echo "$k = ${map[$k]}"
done
echo "${map[@]}"            # values, unordered
[[ -v map[alice] ]] && echo "alice exists"
unset 'map[bob]'
```

**Differences**:
- Declaration: indexed arrays can be implicit (`arr=(...)`); associative *must* be `declare -A` (or `typeset -A`).
- Key type: integer vs string.
- Iteration order: indexed is by index order; associative is *unordered* (hash-based).
- Associative arrays are bash-only (not ksh-compatible in the same syntax) and were added in 4.0 (2009).
- Both: quote the expansion (`"${arr[@]}"`), use `${!arr[@]}` for keys/indices, `${#arr[@]}` for length.

### B17 — Hard
**Answer:**
**Subshell `( ... )`** — commands run in a forked child shell. Variable assignments, `cd`, `shopt`, `set`, `trap`, etc. inside the subshell do **not** affect the parent. The exit status of the group is the exit status of the last command.
```bash
(
  cd /tmp
  x=42
  exit 3
)
echo "$x"   # unset
echo $?     # 3
```

**Group command `{ ...; }`** — commands run in the *current* shell; it's just a syntactic grouping for redirection or conditional execution. Assignments and `cd` persist.
```bash
{
  cd /tmp
  x=42
} > /dev/null
echo "$x"   # 42
```
Note the syntactic quirks of `{ }`: the braces must be separated by whitespace from their contents, and the last command needs a terminator (`;` or newline) before `}`.

**Why piping into `while` loses changes**:
```bash
count=0
seq 1 5 | while read -r n; do
  count=$((count + 1))
done
echo "$count"   # 0, not 5
```
Each component of a pipeline runs in its own *subshell* (in bash by default). The `while` loop on the right runs in a child shell, so `count` is incremented only in that child and discarded when it exits.

**Fixes**:
1. **Process substitution + input redirection** keeps `while` in the current shell:
   ```bash
   while read -r n; do ((count++)); done < <(seq 1 5)
   ```
2. **Here string** for small inputs: `while read ...; done <<< "$data"`.
3. **`shopt -s lastpipe`** (bash 4.2+, **non-interactive** shells only): causes the last command of a pipeline to run in the current shell:
   ```bash
   shopt -s lastpipe
   seq 1 5 | while read -r n; do ((count++)); done
   echo "$count"   # 5
   ```

### B18 — Hard
**Answer:**
**Signals**:
- **SIGINT (2)** — "interrupt": sent by terminal when you hit Ctrl-C. Default action: terminate. Programs typically catch it to clean up gracefully. Conventional exit code `128 + 2 = 130`.
- **SIGTERM (15)** — "terminate": polite request to exit, the default for `kill PID`. Catchable; the target decides how to handle it (graceful shutdown, drain, flush). Conventional exit `143`.
- **SIGHUP (1)** — "hang up": historically sent when the controlling terminal disconnected. Modern daemons reuse it as "reload config". Exit `129` if untrapped.
- **SIGKILL (9)** — *uncatchable, unblockable, unignorable*. The kernel kills the process immediately with no chance to clean up. Use as last resort; prefer TERM first, then KILL after a grace period. Also SIGSTOP (17/19) is similarly untrappable but pauses instead of killing.

Order of escalation most init systems use: `TERM → wait grace period → KILL`.

**Graceful shutdown with background processes**:
```bash
#!/usr/bin/env bash
set -euo pipefail

pids=()

start_worker() {
  some_worker "$1" &
  pids+=($!)
}

shutdown() {
  echo "shutting down..." >&2
  # Forward signal to children; kill -TERM is default.
  for pid in "${pids[@]}"; do
    kill -TERM "$pid" 2>/dev/null || true
  done
  # Give them a few seconds to exit cleanly.
  local deadline=$((SECONDS + 10))
  for pid in "${pids[@]}"; do
    while kill -0 "$pid" 2>/dev/null && (( SECONDS < deadline )); do
      sleep 0.1
    done
    kill -KILL "$pid" 2>/dev/null || true
  done
  wait 2>/dev/null || true
  exit 0
}

trap shutdown INT TERM HUP

start_worker job1
start_worker job2

# Wait for any to exit; re-enter wait if interrupted by signals.
while wait -n 2>/dev/null; do :; done
```

Key points: trap the signals, forward them to children (bash does *not* propagate signals to background jobs automatically), use `wait -n` to block until any child exits while still allowing traps to fire, and fall back to SIGKILL after a deadline.

### B19 — Hard
**Answer:**
```bash
#!/usr/bin/env bash
set -euo pipefail

INPUT="${1:?usage: $0 <logfile>}"
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

JOBS="$(nproc)"
LINES_PER_CHUNK=100000

# 1. Split the log into N numbered chunks.
split -l "$LINES_PER_CHUNK" -d --additional-suffix=.chunk "$INPUT" "$WORK/part-"

# 2. Per-chunk processing function. Must be exported so xargs sh -c can see it.
process_chunk() {
  local f="$1"
  local out="${f}.out"
  # Example: count 5xx responses per URL path.
  awk '$9 ~ /^5[0-9][0-9]$/ { print $7 }' "$f" | sort | uniq -c > "$out" || return $?
}
export -f process_chunk

# 3. Parallel fan-out with xargs -P. Each job writes its own output file,
#    so stdout never interleaves. -print0/-0 handles weird filenames.
find "$WORK" -maxdepth 1 -name 'part-*.chunk' -print0 |
  xargs -0 -n1 -P "$JOBS" bash -c 'process_chunk "$0"' ||
  { echo "one or more workers failed" >&2; exit 1; }

# 4. Merge partial results. For this example, re-aggregate counts per URL.
cat "$WORK"/part-*.chunk.out |
  awk '{ counts[$2] += $1 } END { for (u in counts) printf "%8d %s\n", counts[u], u }' |
  sort -rn
```

**Performance trade-offs**:
- **CPU parallelism vs disk I/O**: splitting forces you to read the file twice (once to split, once per chunk). For I/O-bound workloads on a single spinning disk, more workers can *slow things down* due to seeks. On NVMe or for CPU-heavy awk/regex work, near-linear speedup up to `nproc`.
- **Chunk size**: too small → startup overhead dominates; too large → stragglers. Rule of thumb: aim for each chunk to take 1–10 s.
- **Memory**: each parallel job runs its own process tree; watch RSS × `-P`.
- **Merge cost**: the merge is serial. If the per-chunk output is tiny (aggregations, counts) this is cheap; if it's "just re-split" streams, the merge becomes the bottleneck.

**Error propagation from parallel jobs**:
- `xargs` returns non-zero if any invocation failed (exit codes 123 for 1–125, 124 for a 255, 125 for `xargs` errors), but it does *not* cancel siblings by default.
- Use `xargs --halt now,fail=1` (GNU parallel has richer options) or wrap the loop and check `$?` explicitly.
- Alternative: GNU `parallel` handles `--halt`, progress, per-job logs, and result joining much more cleanly:
  ```bash
  find "$WORK" -name 'part-*.chunk' |
    parallel --halt now,fail=1 -j "$JOBS" process_chunk
  ```
- Always write worker stdout/stderr to per-job files to avoid interleaving, and aggregate after.
- Return non-zero from worker functions on partial failure so `xargs`/`parallel` can see it.

### B20 — Hard
**Answer:**
**`exec` without a command** modifies the *current* shell's file descriptors. **`exec` with a command** replaces the current shell process with that command — no new process, no `$?` after it, no lines below execute:
```bash
exec my_daemon     # shell is replaced; nothing below runs
```
This is the standard way to chain into another program while preserving PID (init scripts, container entrypoints, shebang wrappers).

**FD manipulation with `exec`**:
```bash
exec 3> out.log           # open fd 3 for writing to out.log
echo "hello" >&3          # write to fd 3
exec 3>&-                 # close fd 3

exec 4< in.txt            # fd 4 for reading
while read -r line <&4; do echo "$line"; done
exec 4<&-

exec 5<> /dev/tcp/host/80 # open read/write network socket on fd 5 (bash feature)

exec > >(tee -a log.txt) 2>&1   # redirect ALL further stdout+stderr of the script
```
`3>&-` and `4<&-` close the descriptor. This pattern is useful for scripts that need to log to a file for the remainder of execution, or maintain a long-lived fd to a pipe/socket.

**Bash coprocess** (`coproc`) runs a command asynchronously with its stdin and stdout connected to the parent shell via a pair of pipes:
```bash
coproc BC { bc -l; }         # name "BC", default fds in BC[0] (read) and BC[1] (write)
echo "scale=4; 22/7" >&${BC[1]}
read -r answer <&${BC[0]}
echo "pi ≈ $answer"
exec {BC[1]}>&-              # close write side to signal EOF
wait "$BC_PID"
```
The coprocess's PID is in `${COPROC_PID}` (or `${NAME_PID}` when named), and its fds in `${COPROC[0]}`/`${COPROC[1]}`.

**When to use**: long-lived interactive helpers (a persistent `bc`, `gdb`, `python -i`, a DB client) that you want to drive from a script without re-launching per request. For one-shot "transform data" tasks a regular pipeline is simpler. In practice, coprocesses are niche — most scripts prefer named pipes (`mkfifo`) or just a pipeline, and complex cases escape to Python/Expect.

---

## Section 3: PowerShell (PS1–PS20)

### PS1 — Easy
**Answer:**
- **`Write-Output`** (alias `echo`, or just emitting an expression) puts an object onto the **success pipeline**. It can flow into the next cmdlet, be captured into a variable, redirected, etc. It's how functions return values.
- **`Write-Host`** writes directly to the **host/console** (historically bypassing the pipeline entirely). It returns nothing down the pipeline. In PowerShell 5.0+ it writes to the *Information* stream (stream 6), so it can be redirected with `6>`, but it *still* does not go to the success pipeline.

**Why it matters in pipelines**: because `Write-Host` output can't be piped into other cmdlets or captured, a function that does `Write-Host "processing $x"; return $x * 2` looks right interactively but breaks when consumers try to capture the result:
```powershell
function Bad { Write-Host "hi"; 42 }
$result = Bad    # $result = 42, "hi" bypasses the capture to the console
```
Use `Write-Output` (or just bare expression) to emit data, and reserve `Write-Host` (or better, `Write-Information`, `Write-Verbose`, `Write-Warning`) for messages meant purely for the human. Don Jones' rule: "`Write-Host` is almost always wrong."

### PS2 — Easy
**Answer:**
A PowerShell **pipeline** streams objects (not text) from one cmdlet's output to the next cmdlet's input. Downstream cmdlets can receive input by value (whole object binds to a parameter with `ValueFromPipeline`) or by property name (`ValueFromPipelineByPropertyName`).

- **`ForEach-Object` (alias `foreach`, `%`)** is a **cmdlet** that processes each incoming object *as it streams*. Use when the source is a pipeline, especially for large/infinite sources — memory stays flat:
  ```powershell
  Get-Process | ForEach-Object { $_.Name.ToUpper() }
  ```
  Supports `-Begin`, `-Process`, `-End` script blocks, and since PS 7+ `-Parallel`.

- **`foreach` statement** is a **language keyword** that iterates over a collection already in memory. It does not stream — the right-hand side must be fully evaluated first:
  ```powershell
  foreach ($p in Get-Process) {
      $p.Name.ToUpper()
  }
  ```
  Faster per-iteration (no cmdlet overhead) but needs the whole collection materialized.

**When to use each**:
- `foreach` statement: fixed in-memory collection, performance matters, inside a function where you already have `$items` as an array.
- `ForEach-Object`: the data is coming from a pipeline, you want streaming/low memory, you want `-Parallel`, or you're writing a one-liner.

Note that inside a `ForEach-Object` block, `$_` (or `$PSItem`) is the current object; inside a `foreach` statement, you name the loop variable explicitly.

### PS3 — Medium
**Answer:**
- **`[hashtable]`** — an ordered-ish key/value dictionary (`@{ key = value }`). Unordered by default (use `[ordered]@{...}` for insertion order). Keys/values are untyped. Used for lookup tables, splatting parameters, building JSON inputs. Supports `.ContainsKey()`, `.Keys`, `.Values`, `$ht[$key]` indexing.
  ```powershell
  $ht = @{ Name = 'Ada'; Age = 30 }
  $ht['Name']        # 'Ada'
  $ht.Keys
  ```

- **`[PSCustomObject]`** — a first-class object with typed members; shows nicely in `Format-Table`, supports dot-property access, round-trips through `Export-Csv`, `ConvertTo-Json`, `Select-Object`, and the pipeline generally. Since PS 3.0 you create it from an ordered hashtable with a cast:
  ```powershell
  $obj = [PSCustomObject]@{ Name = 'Ada'; Age = 30 }
  $obj.Name          # 'Ada'
  $obj | Format-Table
  ```
  Properties remain in the order you wrote them (the `[PSCustomObject]` cast implicitly treats the literal as ordered).

**When to use which**:
- Hashtable for: splatting, lookups, passing options, building request bodies, grouping by key.
- PSCustomObject for: records/rows that will flow through the pipeline, be displayed, exported to CSV/JSON, or have dot-access semantics.

**Conversions**:
```powershell
# hashtable → PSCustomObject
$obj = [PSCustomObject]$ht

# PSCustomObject → hashtable
$ht = @{}
$obj.PSObject.Properties | ForEach-Object { $ht[$_.Name] = $_.Value }
```

### PS4 — Medium
**Answer:**
PowerShell distinguishes two kinds of errors:

- **Terminating errors** stop the current pipeline and propagate up. Thrown via `throw`, `$PSCmdlet.ThrowTerminatingError()`, a .NET exception in a cmdlet, or a non-terminating error promoted by `-ErrorAction Stop`. Caught by `try/catch`/`trap`.
- **Non-terminating errors** are written to the error stream (`$Error`, stream 2) but execution continues (e.g., `Get-ChildItem` on a folder containing one unreadable file). By default `try/catch` does **not** catch these.

**`-ErrorAction`** (common parameter, alias `-ea`) overrides error behavior *per call*:
- `Continue` (default) — write error and keep going.
- `Stop` — convert to a terminating error. Now `try/catch` works.
- `SilentlyContinue` — suppress and keep going.
- `Ignore` — suppress and don't even add to `$Error`.
- `Inquire` — prompt.

**`$ErrorActionPreference`** — session-wide default (`Continue` by default). Set to `Stop` in scripts that want strict error handling (combined with `Set-StrictMode`).

**`try { } catch { } finally { }`** — catches *terminating* errors. Inside `catch`, `$_` (or `$PSItem`) is an `ErrorRecord`. You can filter by exception type:
```powershell
try {
    Get-Content 'c:\missing.txt' -ErrorAction Stop
} catch [System.IO.FileNotFoundException] {
    Write-Warning "file not found"
} catch {
    Write-Error "other error: $($_.Exception.Message)"
} finally {
    # always runs
}
```

**Interaction**:
1. A cmdlet emits a non-terminating error.
2. Its `-ErrorAction` (or, if unset, `$ErrorActionPreference`) decides what to do.
3. If the effective action is `Stop`, the error becomes terminating and unwinds to the nearest `try/catch` (or ends the pipeline).
4. If not `Stop`, the error is written to the error stream; `$Error[0]` holds the latest record; execution continues.

Use `-ErrorAction Stop` on calls you want to catch, and set `$ErrorActionPreference = 'Stop'` at script top for "fail fast" behavior.

### PS5 — Medium
**Answer:**
**Splatting** is a way to pass a collection of parameters to a cmdlet using a hashtable (for named parameters) or array (for positional), using `@name` instead of `$name` in the call:

```powershell
$params = @{
    Path        = 'C:\data'
    Recurse     = $true
    Filter      = '*.log'
    ErrorAction = 'Stop'
}
Get-ChildItem @params
```

PowerShell unpacks the hashtable into `-Path C:\data -Recurse -Filter *.log -ErrorAction Stop`. Each key/value pair becomes one `-Key Value` pair. For switch parameters set the value to `$true`/`$false`.

Array splatting covers positional args:
```powershell
$args = 'source.txt', 'dest.txt'
Copy-Item @args
```

**Why splatting**:
- Avoids monster long lines (readability).
- Lets you build parameter sets conditionally:
  ```powershell
  $p = @{ Path = $file }
  if ($recurse) { $p.Recurse = $true }
  Get-ChildItem @p
  ```
- Facilitates forwarding arguments between wrapper functions.

**vs passing a hashtable as a single value**:
```powershell
Get-ChildItem -Path $params   # WRONG — treats the whole hashtable as -Path
Get-ChildItem @params         # RIGHT — unpacks into named parameters
```
The `@` sigil vs `$` is the signal to PowerShell's parameter binder to unpack. Without it, the hashtable is just one object and probably binds to the first positional parameter (or fails).

### PS6 — Medium
**Answer:**
**PowerShell remoting** executes commands on a remote computer and streams serialized objects back. Built on top of WS-Management (WinRM) on Windows and, since PowerShell 6+, optionally OpenSSH.

- **`Invoke-Command -ComputerName host -ScriptBlock { ... }`** — sets up an *ephemeral* session, runs the script block (in parallel across multiple computers if you pass a list), and returns the results. Good for fan-out and automation:
  ```powershell
  Invoke-Command -ComputerName srv1,srv2,srv3 -ScriptBlock { Get-Service bits }
  ```
  Can also accept `-Session` to reuse a persistent session or `-AsJob` for background.

- **`Enter-PSSession -ComputerName host`** — opens an *interactive* session where your prompt is now remote; every command runs on the remote machine until `Exit-PSSession`. Good for troubleshooting, not for scripts.
  ```powershell
  Enter-PSSession -ComputerName srv1
  [srv1]: PS> Get-Service bits
  [srv1]: PS> exit
  ```

**Protocols**:
- **WinRM** (Windows default): HTTP/5985 or HTTPS/5986, SOAP-based, Kerberos/NTLM auth, configured with `Enable-PSRemoting`, `winrm quickconfig`. Windows-only on the listener side.
- **SSH** (PowerShell 6+, cross-platform): uses OpenSSH; specify `-HostName` and `-UserName` or `-SSHTransport`. Works to/from Linux and macOS. Required for PSRemoting between non-Windows hosts.

Related: `New-PSSession` creates a persistent session you can pass via `-Session` to `Invoke-Command`/`Enter-PSSession` (avoids reconnection overhead). Results cross the wire via CLIXML serialization — complex objects become "deserialized" property bags on the client side (no live methods).

### PS7 — Hard
**Answer:**
```powershell
function Get-Items {
    $result = @()
    $result += "one"
    return $result
}
$x = Get-Items
$x.GetType().Name   # String   ← NOT Object[]
```

**Why**: PowerShell functions return *everything they emit* to the success pipeline, and the **pipeline unwraps single-element collections** into their lone member. The array `@('one')` entering the pipeline becomes just the string `'one'` on the receiving end. `return` is not special — it's just `$result; return` — the unwrapping happens at the function boundary.

**Zero items**:
```powershell
function Get-Items {
    $result = @()
    return $result
}
$x = Get-Items
$x -eq $null        # True  (empty array becomes $null)
```
An empty array goes into the pipeline, produces no elements, so `$x` is `$null`. This is a classic foot-gun.

**Correct patterns** (any of these work):
1. **Force array on the receiving side** with `@(...)`:
   ```powershell
   $x = @(Get-Items)     # always an array (0, 1, or N items), safe to call .Count, index, foreach
   ```
2. **Type-constrain the variable**:
   ```powershell
   [array]$x = Get-Items
   [string[]]$x = Get-Items
   ```
3. **Use `Write-Output -NoEnumerate`** to emit the array as a single object:
   ```powershell
   return ,$result                      # unary comma = 1-element outer array, so inner stays intact
   # or
   Write-Output -NoEnumerate $result
   ```
4. **Return a `[List[T]]`** instead of an array — generics aren't unwrapped:
   ```powershell
   $result = [System.Collections.Generic.List[string]]::new()
   $result.Add('one')
   return ,$result   # still need the comma, or cast at call site
   ```

Best practice: inside functions, just emit objects (`$obj` on its own line) and let callers wrap with `@(...)` when they need to guarantee array semantics. Avoid `$result += ...` patterns entirely — they're O(n²) because arrays are immutable; prefer `[List[T]]`.

### PS8 — Hard
**Answer:**
**`[scriptblock]`** — an unnamed block of PowerShell code wrapped in `{ }`, a first-class value you can store, pass, and invoke later with `&` or `.Invoke()`:
```powershell
$sb = { param($x) $x * 2 }
& $sb 21   # 42
```
Script blocks can accept parameters (`param(...)`), capture no enclosing scope by default (they execute in a fresh scope when invoked with `&`), and can be serialized/sent to remote sessions.

**Function** — a named, scoped unit with advanced features (`[CmdletBinding()]`, parameter attributes, `Begin`/`Process`/`End`, help metadata, discoverability via `Get-Command`). A function defined in your session lives in the function drive (`Function:\`).

Key differences:
- Script blocks are ad hoc; functions are registered and discoverable.
- Script blocks are easier to marshal across session/thread boundaries.
- Functions support the full advanced-function binding surface without extra ceremony.

**Passing a scriptblock to a remote session**:
```powershell
Invoke-Command -ComputerName srv1 -ScriptBlock { Get-Service bits }
```
The block is serialized, sent, and executed remotely. Local variables are **not** captured; use `-ArgumentList` or `$using:`:
```powershell
$svc = 'bits'
Invoke-Command -ComputerName srv1 -ScriptBlock { Get-Service $using:svc }
# or
Invoke-Command -ComputerName srv1 -ScriptBlock { param($name) Get-Service $name } -ArgumentList $svc
```

**The double-hop problem**: when you remote from machine A to B, B uses its network-logon credentials to act on your behalf. If code on B then tries to authenticate *onwards* to machine C (SMB share, another remoting session, SQL with Windows auth), the network logon cannot delegate — by default Kerberos forbids forwarding credentials to prevent credential theft. B has no password for you. C denies access.

**Solutions**:
1. **CredSSP** — `Enable-WSManCredSSP -Role Client -DelegateComputer 'B'` on A and `Enable-WSManCredSSP -Role Server` on B, then `Invoke-Command -Authentication CredSSP -Credential $c`. CredSSP forwards the actual credentials; powerful but has security implications (the credentials live in memory on B), so many enterprises disable it.
2. **Kerberos constrained/resource-based constrained delegation (RBCD)** — configure AD so that B is allowed to delegate to C on behalf of the user. The modern recommendation: no credentials exposed, finer-grained.
3. **Pre-provisioned credentials** — pass a `PSCredential` object as an argument and have the remote side use it explicitly (`Invoke-Command -Credential $using:cred ...`).
4. **Invoke-Command with `-ArgumentList` or `-Session`** to reuse a single hop — avoid the double hop entirely where possible.
5. **JEA / `PSSessionConfiguration -RunAsCredential`** — let the endpoint run as a service account with the right privileges so the caller never needs to delegate.

### PS9 — Easy
**Answer:**
- **`@( ... )`** is the **array subexpression operator**. It runs the expression inside and guarantees the result is an array (wrapping a scalar, returning an empty array if nothing was emitted).
- **`[array]`** is a *type* (alias for `System.Array`, effectively `[object[]]` when used as a cast). You can cast with `[array]$x` or type-constrain `[array]$x = ...`.

**Force a single result into an array**:
```powershell
$x = @(Get-ChildItem C:\maybe-one-file)   # always an array
# or
[array]$x = Get-ChildItem C:\maybe-one-file
# or (unary comma: wrap in a 1-element array; if original is array, this makes a nested one — usually not what you want)
$x = ,(Get-ChildItem ...)
```
The `@(...)` form is idiomatic and safe whether the expression returns 0, 1, or N objects. Without it, a single-result command returns the bare object and `.Count` / indexing can surprise you. (In PS 3.0+ a scalar even supports `.Count` returning 1 and `[0]` returning itself, so this is less painful than it used to be — but structural code like `foreach` over `$null` still bites.)

**Indexing `$null` vs empty array**:
```powershell
$null[0]     # $null (PowerShell returns $null for any index into $null, no error by default)
@()[0]       # $null (index out of bounds on empty array → $null, no error)
```
Both silently produce `$null` in default (non-strict) mode. With `Set-StrictMode -Version 3.0` (or `Latest`), an out-of-bounds index on an array becomes an error; `$null[0]` still yields `$null`. Similarly, enumerating `$null` with `foreach` iterates zero times in modern PS; in legacy strict mode or older versions it could be an error.

### PS10 — Easy
**Answer:**
PowerShell comparison operators are **case-insensitive by default** and work on pipelines (they also filter when applied to collections).

- **`-eq` / `-ne`** — equality / inequality. On collections, filters: `1,2,3 -eq 2` → `2`.
- **`-lt -le -gt -ge`** — numeric/string ordering.
- **`-like` / `-notlike`** — wildcard match (`*`, `?`, `[abc]`). Good for filename-style globs: `$name -like '*.log'`.
- **`-match` / `-notmatch`** — regex match. Populates `$Matches` hashtable with captures on success: `'abc123' -match '(\d+)'; $Matches[1]` → `'123'`.
- **`-contains` / `-notcontains`** — **collection contains a scalar**: `1,2,3 -contains 2` → `True`. Does *not* do substring search.
- **`-in` / `-notin`** — **scalar is in a collection** (reverse of `-contains`): `2 -in 1,2,3` → `True`. Added in PS 3.0.
- **`-replace`** — regex replace: `'foo' -replace 'o','0'` → `'f00'`.

**Case-sensitive variants**: prepend `c`: `-ceq`, `-cne`, `-clike`, `-cmatch`, `-ccontains`, `-cin`, etc. Prepending `i` (`-ieq`, `-ilike`) makes the case-insensitivity explicit — useful when your team's style guide requires clarity. The default is "insensitive" precisely because Windows paths, environment variables, and AD are case-insensitive.

**`-contains` vs `-in`** — same operation, operands reversed:
- `$collection -contains $item` — "does this collection contain the item?"
- `$item -in $collection` — "is this item in the collection?"
`-in` often reads more naturally when the scalar is the left-hand focus (`if ($role -in 'admin','owner')`). Both are O(n) linear scans — for large lookups, use a `[hashset]` or `[hashtable]` for O(1) membership.

`-eq` applied to a collection returns the matching elements, not a boolean: `1,2,3,2 -eq 2` → `2,2`. Use `-contains`/`-in` (or `$null -ne ($a -eq $b)`) when you want a boolean.

### PS11 — Easy
**Answer:**
A **module** is a reusable, versioned package of PowerShell functions, cmdlets, variables, aliases, and/or DSC resources, loaded via `Import-Module` or auto-loaded when you call one of its commands (PS 3+).

**Module forms**:
- **Script module (`.psm1`)** — a plain PowerShell file containing functions and code. `Import-Module .\Foo.psm1` runs the file in its own scope and exports functions (by default everything; filtered by `Export-ModuleMember` or the manifest's `FunctionsToExport`).
- **Manifest module (`.psd1`)** — a hashtable file describing the module: version, author, root module (`RootModule = 'Foo.psm1'` or a DLL), required modules, PowerShell version, exported functions/cmdlets/variables/aliases, file list, format/type data. A manifest adds discoverability, versioning, dependency declaration, and signing metadata. `Test-ModuleManifest` validates it.
- **Binary module** — a compiled .NET assembly (`.dll`) containing classes derived from `Cmdlet` or `PSCmdlet`, typically written in C#. Loaded with `Import-Module Foo.dll`. Full speed of .NET, full access to the PowerShell runtime; used for complex cmdlets and performance-critical work.

Modules are discovered via `$env:PSModulePath` (similar to Unix `PATH`), a semicolon/colon-separated list of directories. Each directory contains `ModuleName/ModuleName.psd1` (or `.psm1`).

**`Import-Module`** loads a module into the current session:
```powershell
Import-Module Foo                     # search PSModulePath
Import-Module .\Foo\Foo.psd1          # explicit path
Import-Module Foo -RequiredVersion 1.2.3
Import-Module Foo -Force              # reload
Import-Module Foo -Prefix Bar         # rename exported commands to avoid conflicts
```
Auto-loading (since PS 3) means you usually don't need explicit `Import-Module` in scripts — calling `Get-Foo` triggers it if the command is found in an on-disk module. `Remove-Module` unloads. `Get-Module` lists loaded modules, `Get-Module -ListAvailable` lists installed ones.

### PS12 — Easy
**Answer:**
- **`"..."` (double-quoted string)** — expands `$var`, `$env:X`, `${complex name}`, and, with `$(...)`, full subexpressions. Supports escape sequences with the **backtick** as the escape character (`` `n `` newline, `` `t `` tab, `` `" `` literal quote, `` `$ `` literal dollar, `` `0 `` null). Uses format operator `-f` for composite strings.
  ```powershell
  $name = 'Ada'
  "Hello, $name! Year: $(Get-Date -Format yyyy)"
  # Hello, Ada! Year: 2026
  ```

- **`'...'` (single-quoted string)** — literal. No expansion, no escapes (except `''` to embed a single quote). Use for fixed strings, especially regexes and paths.

**Including expressions in interpolated strings**:
- Simple variable: `"$name"`.
- Property/method: wrap in `$(...)` — this is the *subexpression operator*:
  ```powershell
  "Uppercase: $($name.ToUpper())"
  "Count: $($list.Count)"
  ```
  Just `"$name.ToUpper()"` would give `Ada.ToUpper()` — property access is not interpolated without `$()`.
- Format operator `-f`:
  ```powershell
  '{0} is {1}' -f $name, $age
  ```

**Here-string** — multi-line string literal that ignores embedded quotes. Two flavors:
- **Expanding** (`@"..."@`): expansion rules of double-quoted strings.
  ```powershell
  $text = @"
  Hello, $name.
  Today is $(Get-Date -Format d).
  Path = "C:\Users\$name"
  "@
  ```
- **Literal** (`@'...'@`): rules of single-quoted strings — great for JSON/HTML/SQL templates.
  ```powershell
  $json = @'
  {
      "name": "Ada"
  }
  '@
  ```
Here-string rules: `@"` must be followed by a newline, and the closing `"@` must be at column 0 of its line with nothing before it (not even whitespace).

### PS13 — Easy
**Answer:**
**`Get-Member`** (alias `gm`) reveals the *type* and *members* (properties, methods, events) of the objects coming down the pipeline. It's the universal discovery tool:
```powershell
Get-Process | Get-Member
Get-Service | Get-Member -MemberType Method
'hello' | Get-Member
```
The output lists each member with its kind (`Property`, `Method`, `ScriptProperty`, `NoteProperty`, `AliasProperty`, `Event`) and the defining type. It's how you learn "what can I do with this object?" — always pipe an unfamiliar object to `Get-Member` first.

**Member kinds**:
- **Property** — a real .NET property from the underlying type (e.g., `Process.ProcessName`).
- **Method** — a real .NET method (e.g., `String.ToUpper()`).
- **NoteProperty** — a simple name/value pair added dynamically (this is what `PSCustomObject` literals and `Add-Member -MemberType NoteProperty` produce; they aren't defined on the underlying .NET type).
- **ScriptProperty / ScriptMethod** — dynamic members implemented with a PowerShell script block, attached via the extended type system (`Types.ps1xml`).
- **AliasProperty** — a member that just aliases another (e.g., `Count` → `Length`).

**`Select-Object` vs `Where-Object`** (they are often confused but do totally different things):
- **`Where-Object`** (alias `?`) — **filters rows** (objects). Evaluates a condition per object; keeps those where it is true.
  ```powershell
  Get-Process | Where-Object { $_.WS -gt 200MB }
  Get-Service | Where-Object Status -eq 'Running'   # simplified syntax (PS 3+)
  ```
- **`Select-Object`** (alias `select`) — **projects columns** (properties) and/or limits count. Picks properties, creates new calculated properties, slices with `-First`/`-Last`/`-Skip`, returns distinct with `-Unique`:
  ```powershell
  Get-Process | Select-Object Name, Id, @{Name='MB'; Expression={[math]::Round($_.WS/1MB,1)}} -First 5
  ```
Mnemonic: `Where-Object` filters rows, `Select-Object` picks columns (like SQL `WHERE` vs `SELECT`).

### PS14 — Medium
**Answer:**
PowerShell classes (PS 5.0+, keyword `class`) let you define types with properties, methods, constructors, inheritance, and enums directly in PowerShell:
```powershell
class Animal {
    [string]$Name
    [int]$Age

    Animal([string]$name, [int]$age) {
        $this.Name = $name
        $this.Age = $age
    }

    [string] Describe() { return "$($this.Name) ($($this.Age))" }
}

class Dog : Animal {
    Dog([string]$name, [int]$age) : base($name, $age) {}
    [string] Bark() { return "$($this.Name) says woof" }
}
```
Under the hood they compile to real .NET types and are implemented as such.

**Differences from C# classes / limitations**:
- **Single inheritance only** (like C#), and the base must be another PowerShell class or a .NET class available at parse time.
- **Interface support is limited** — PS 5.1 supports implementing interfaces, but with quirks (methods must exactly match signatures; default interface methods from C# 8+ aren't usable).
- **No `protected`/`internal` visibility** — only implicitly public for methods; `hidden` keyword gives IntelliSense-level hiding but not true access control.
- **Constructors don't support named/optional parameters natively**; you chain with `: base(...)` for inheritance and define overloads for defaults.
- **Type resolution is at parse time** — a class that references a type from a module must be loaded via `using module Foo` (not `Import-Module`), because PS parses scripts before `Import-Module` runs.
- **No generics authoring** (you can *use* generics from .NET, not define generic PS classes).
- **No partial classes, no `static` constructors in the full C# sense**, no operator overloading.
- **Classes are scoped to the file/module** that defines them; exporting them across modules is clunky (requires `using module`).
- **Reloading is painful** — once a class is defined in a session, you can't redefine it without `-Force` reloads or a new session, making iterative development slow.

**When to use a class vs a function**:
- **Use a class** when you need: a strongly typed data record with methods, DSC resources (classes are the modern DSC authoring model), custom .NET-style types to pass between components, implementing interfaces required by external APIs, or encapsulating state with behavior.
- **Use a function** (especially an advanced function with `[CmdletBinding()]`) for almost everything else: tools, pipeline consumers, scripts. Functions get the full PowerShell binding surface (pipelines, parameter sets, ShouldProcess, verbose/debug, help) that classes do not.

Idiom: "Script in functions, model in classes." Most day-to-day scripting needs zero classes; use `[PSCustomObject]` for simple records.

### PS15 — Medium
**Answer:**
An **advanced function** is a PowerShell function that opts into the full cmdlet-style parameter binding engine by adding `[CmdletBinding()]` (or adding parameter attributes like `[Parameter()]`). This transforms it from a script function into something that behaves almost identically to a compiled cmdlet.

```powershell
function Get-WidgetInfo {
    [CmdletBinding(SupportsShouldProcess, DefaultParameterSetName='ByName')]
    param(
        [Parameter(Mandatory, Position=0, ValueFromPipeline, ValueFromPipelineByPropertyName,
                   ParameterSetName='ByName')]
        [string]$Name,

        [Parameter(Mandatory, ParameterSetName='ById')]
        [int]$Id,

        [ValidateSet('A','B','C')]
        [string]$Kind = 'A'
    )
    begin   { Write-Verbose 'starting' }
    process {
        if ($PSCmdlet.ShouldProcess($Name, 'Query')) {
            # ... real work ...
        }
    }
    end     { Write-Verbose 'done' }
}
```

**`[CmdletBinding()]` enables**:
- **Common parameters** automatically: `-Verbose`, `-Debug`, `-ErrorAction`, `-ErrorVariable`, `-WarningAction`, `-InformationAction`, `-OutVariable`, `-OutBuffer`, `-PipelineVariable`.
- **`$PSCmdlet`** automatic variable (`WriteVerbose`, `ThrowTerminatingError`, `ShouldProcess`, `ShouldContinue`, `MyInvocation`).
- Strict parameter binding — unknown parameters error instead of going into `$args`.

**`SupportsShouldProcess`** adds the `-WhatIf` and `-Confirm` common parameters automatically and lets you guard destructive operations with `$PSCmdlet.ShouldProcess($target, $action)`, which returns `$false` under `-WhatIf` (so the operation is skipped and logged) and prompts for confirmation when the confirm impact meets the user's preference.

**`DefaultParameterSetName`** designates which parameter set wins when PowerShell can't disambiguate from the supplied arguments. Parameter sets (`ParameterSetName='Foo'` on `[Parameter]` attributes) let one function expose multiple mutually exclusive usage patterns — e.g., "by name" vs "by id".

**`ValueFromPipeline`** binds the whole incoming pipeline object to this parameter. **`ValueFromPipelineByPropertyName`** binds to a property of the incoming object with the same name (or listed in `Aliases`). Together they make a function act like a pipeline cmdlet.

**Block semantics — `begin`, `process`, `end`** (and PS 7.3+ `clean`):
- **`begin`** — runs **once**, before any pipeline input is received. Use for setup, opening connections.
- **`process`** — runs **once per input object**. This is where pipeline parameters are bound to their current value. For non-pipeline calls, `process` still runs once.
- **`end`** — runs **once** after all input has been processed. Use for teardown, final output.
- **`clean`** — guaranteed cleanup even if the pipeline was cancelled (PS 7.3+).

If you omit `begin`/`process`/`end` blocks and just write code in the function body, it's implicitly the `end` block — which means pipeline input isn't streamed, it's all collected first. To process streamed input, always use an explicit `process { }` block.

### PS16 — Medium
**Answer:**
PowerShell **providers** expose disparate data stores through a uniform drive/path abstraction. Any provider-aware cmdlet (`Get-Item`, `Get-ChildItem`, `Get-Content`, `Set-Content`, `Test-Path`, `Remove-Item`, `New-Item`, `Get-ItemProperty`, `Set-Location`, etc.) can operate across any provider using `<Drive>:\<path>` syntax.

Standard built-in providers:
- **FileSystem** — disks (`C:`, `D:`, etc.).
- **Registry** — Windows registry (`HKLM:`, `HKCU:`).
- **Environment** — process env vars (`Env:`).
- **Variable** — session variables (`Variable:`).
- **Function** — loaded functions (`Function:`).
- **Alias** — aliases (`Alias:`).
- **Certificate** — cert stores (`Cert:`).
- **WSMan** — WS-Management configuration.

Discover with `Get-PSProvider` and `Get-PSDrive`.

Because `Get-ChildItem` (alias `dir`, `ls`) dispatches to whichever provider owns the drive, the same cmdlet lists files, registry subkeys, variables, or certificates:
```powershell
Get-ChildItem C:\Windows          # files
Get-ChildItem Env:                # env vars
Get-ChildItem Function:           # functions in the session
Get-ChildItem Cert:\LocalMachine\My   # certificates
```

**Registry like a filesystem**:
```powershell
Set-Location HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion
Get-ChildItem                          # list subkeys (like dirs)
Get-ItemProperty .                     # list values of this key (values are "properties", not children)
Get-ItemProperty . -Name ProductName
(Get-ItemProperty . -Name BuildLab).BuildLab

New-Item -Path HKCU:\Software\MyApp -Force
New-ItemProperty -Path HKCU:\Software\MyApp -Name Version -Value '1.0' -PropertyType String
Remove-Item -Path HKCU:\Software\MyApp -Recurse
```
Key distinction: in the registry provider, **subkeys are children** (enumerated by `Get-ChildItem`) but **values are properties** of a key (read/written with `Get-ItemProperty`/`Set-ItemProperty`/`New-ItemProperty`). This is the only slightly tricky part — everything else reuses the same cmdlets you'd use on the filesystem.

Custom providers can be written in C#; examples include SQL Server's `SQLSERVER:`, Git providers, etc.

### PS17 — Hard
**Answer:**
**Runspace** — the fundamental unit of PowerShell execution: a host for the engine state (session state, variables, modules, loaded types). Each runspace is single-threaded: commands run sequentially in it. A PS session *is* a runspace. You create one directly with `[runspacefactory]::CreateRunspace()` or `[powershell]::Create()` (which creates an implicit runspace).

**`[powershell]`** — a pipeline builder bound to a runspace. You add commands/scripts and call `.Invoke()` (synchronous) or `.BeginInvoke()` (async). Multiple `[powershell]` objects can share a runspace pool.

**RunspacePool** (`[runspacefactory]::CreateRunspacePool(min, max)`) — a pool of runspaces for parallel reuse. Instead of creating N runspaces by hand, you open the pool and assign each `[powershell]` object to it (`ps.RunspacePool = $pool`); up to `max` runs concurrently.

**Thread safety**:
- Each runspace is single-threaded internally — no concurrency inside one runspace.
- Variables and modules are **per-runspace** — modifying `$global:x` in one runspace is invisible to another.
- Sharing state across runspaces requires thread-safe .NET collections (`[System.Collections.Concurrent.ConcurrentBag[T]]`, `[System.Collections.Concurrent.ConcurrentDictionary[K,V]]`) or explicit locks (`[System.Threading.Monitor]`).
- The host's output synchronization (console writing) is the host's problem; data collected via `BeginInvoke(inputs, outputs)` into a `PSDataCollection` is thread-safe.

**`ForEach-Object -Parallel` (PS 7.0+)** — the high-level, idiomatic approach. Creates a runspace pool under the covers and dispatches each iteration onto it:
```powershell
1..20 | ForEach-Object -Parallel {
    Start-Sleep -Seconds 1
    "Done $_ on thread $([Threading.Thread]::CurrentThread.ManagedThreadId)"
} -ThrottleLimit 5
```
- Pass variables with `$using:var` (captured by value, serialized).
- `-ThrottleLimit` caps concurrency.
- `-AsJob` returns a job object.
- Each iteration runs in a fresh runspace scope — modules/loaded types from the parent are **not** available unless re-imported or loaded via `-UseNewRunspace`/script prelude.
- Overhead is non-trivial; don't use it for many short tasks (start-up cost dominates).

**Manual runspace management** — still necessary when you need:
- A **persistent, reusable** pool across multiple jobs.
- Fine control over `InitialSessionState` (pre-import modules, variables, types).
- Working in Windows PowerShell 5.1 (no `-Parallel`).
- Passing live objects without `$using:` serialization.

```powershell
$iss = [System.Management.Automation.Runspaces.InitialSessionState]::CreateDefault()
$iss.ImportPSModule('MyModule')
$pool = [runspacefactory]::CreateRunspacePool(1, 10, $iss, $Host)
$pool.Open()

$jobs = foreach ($i in 1..20) {
    $ps = [powershell]::Create()
    $ps.RunspacePool = $pool
    $null = $ps.AddScript({ param($n) "processed $n" }).AddArgument($i)
    [pscustomobject]@{ PS = $ps; Handle = $ps.BeginInvoke() }
}
$results = foreach ($j in $jobs) {
    $j.PS.EndInvoke($j.Handle)
    $j.PS.Dispose()
}
$pool.Close(); $pool.Dispose()
```

Trade-offs: `ForEach-Object -Parallel` is far simpler; manual runspaces win on reuse, startup cost, and PS 5.1 support.

### PS18 — Hard
**Answer:**
**PSScriptAnalyzer** (module `PSScriptAnalyzer`, cmdlet `Invoke-ScriptAnalyzer`) is the official PowerShell **static analyzer/linter**. It parses scripts and modules (without executing them) using the PowerShell AST and applies a catalog of rules that check for stylistic issues, common bugs, security smells, and compatibility problems.

```powershell
Install-Module PSScriptAnalyzer
Invoke-ScriptAnalyzer -Path .\src -Recurse
Invoke-ScriptAnalyzer -Path .\foo.ps1 -Severity Warning,Error
```

**Rules** — each is a named check such as:
- `PSAvoidUsingCmdletAliases` — don't use `gci`, `%`, `?` in scripts.
- `PSUseApprovedVerbs` — function names must use verbs from `Get-Verb`.
- `PSAvoidUsingPlainTextForPassword` — don't declare a `[string]$Password`; use `[securestring]` or `[PSCredential]`.
- `PSUseDeclaredVarsMoreThanAssignments` — catches unused variables.
- `PSUseShouldProcessForStateChangingFunctions` — verbs like `Set-`, `Remove-` should support `-WhatIf`/`-Confirm`.
- `PSAvoidUsingInvokeExpression` — `Invoke-Expression` is dangerous.
- `PSUseConsistentIndentation`, `PSUseConsistentWhitespace` — formatter rules.
- `PSAvoidUsingWriteHost` (with caveats).

**Severity levels**: `Information`, `Warning`, `Error`, plus `ParseError`. You filter with `-Severity` and decide which levels break your build.

**Custom rules**: you can write your own rules as .NET DLLs (`IScriptRule`) or PowerShell modules following the `AstVisitor` pattern, and load them with `Invoke-ScriptAnalyzer -CustomRulePath .\MyRules`. Useful for team-specific conventions.

**Configuration / suppression**:
- Project-wide settings via a `PSScriptAnalyzerSettings.psd1` hashtable (`-Settings path`), letting you `IncludeRules`, `ExcludeRules`, tweak per-rule options (indentation width, PSAvoidLongLines, compatible PowerShell/OS/modules).
- Per-file or per-function suppression with `[System.Diagnostics.CodeAnalysis.SuppressMessageAttribute]`:
  ```powershell
  [Diagnostics.CodeAnalysis.SuppressMessageAttribute(
      'PSAvoidUsingWriteHost', '', Justification = 'interactive tool, direct console output wanted'
  )]
  param()
  ```
- Line-level comments (`# PSSA ...`) aren't a thing — you suppress at function/file scope via the attribute.

**CI/CD integration**:
- GitHub Actions: `Invoke-ScriptAnalyzer -Path . -Recurse -Severity Error | ForEach-Object { ... }`, fail the step if any records are returned, or use the community action `microsoft/psscriptanalyzer-action`.
- Azure DevOps: run in a `PowerShell@2` task, convert results to SARIF or NUnit XML and publish.
- Pre-commit: via the `pre-commit-powershell` hook or a git hook that runs `Invoke-ScriptAnalyzer -EnableExit` (non-zero exit on findings above threshold).
- Editor: built into the PowerShell VS Code extension (shows warnings inline; runs Format Document via PSSA's formatter rules).

Typical enforcement: fail CI on `Error` and `Warning`, let `Information` slide, pin the rule set in a versioned `PSScriptAnalyzerSettings.psd1` so all contributors lint the same way.

### PS19 — Hard
**Answer:**
When code crosses a boundary — remoting, background job, parallel foreach — it leaves the current runspace, so it can't see your local variables automatically. PowerShell offers two mechanisms:

**`$using:`** (PS 3.0+) — inside a script block destined for another runspace, `$using:localVar` copies the local variable's value *into* the remote script block's scope.
```powershell
$host = 'srv1'
Invoke-Command -ComputerName $host -ScriptBlock { Get-Service $using:host }
Start-Job -ScriptBlock { param() "host is $using:host" } | Receive-Job -Wait -AutoRemoveJob
1..10 | ForEach-Object -Parallel { "$using:host : $_" }
```
- Value is captured **once**, at the moment the scriptblock is sent, via CLIXML serialization.
- Works with `Invoke-Command`, `Start-Job`, `Start-ThreadJob`, `ForEach-Object -Parallel`, `Invoke-Command -Session`.
- You cannot assign to `$using:x` — it's read-only.
- Complex live objects (`Process`, DB connections, runspaces) can't be serialized and will arrive as inert property bags.

**`-ArgumentList` / `$args`** — explicit argument passing:
```powershell
Invoke-Command -ComputerName srv1 -ScriptBlock { param($h) Get-Service $h } -ArgumentList $host
Start-Job -ScriptBlock { param($h) "$h" } -ArgumentList $host
```
- Passed positionally; the script block declares `param(...)`.
- Also serialized via CLIXML but explicit (arguably clearer for long-lived code and matches the "parameters on function" mental model).

**`ForEach-Object -Parallel`** accepts only `$using:` (no `-ArgumentList`). Background jobs accept both. `Start-ThreadJob` (fast, in-proc) also accepts both.

**Serialization limits — CLIXML**:
- All cross-runspace data uses CLI XML (`System.Management.Automation.PSSerializer`).
- Primitive types, `DateTime`, `TimeSpan`, `Uri`, `Guid`, `Version`, `string`, arrays, hashtables, and `PSCustomObject` **round-trip with full fidelity**.
- **Rich .NET objects** (Process, FileInfo, etc.) are serialized as **property bags** — you get a `Deserialized.*` object with values but *no methods* and no live reference. Example: after remoting, `$proc | Stop-Process` won't work because the deserialized Process has no `Kill()` method; you'd need to call `Stop-Process -Id $proc.Id` explicitly.
- **Default depth is 1** for `Invoke-Command` and similar (configurable per session via `PSSessionConfiguration` or with `[PSSerializer]::Serialize(obj, depth)`). Nested objects beyond the depth are converted to strings. Symptoms: nested hashtables come back with `System.Collections.Hashtable` as the value instead of data.
- **Circular references** are truncated.
- **Delegates, live handles, and runspaces** cannot be sent at all.

Practical implications:
1. Treat remoted/parallelized data as *immutable value records*.
2. Do any method calls on the remote side before returning.
3. For deep objects, increase the serialization depth on the `PSSessionConfiguration` (`Register-PSSessionConfiguration -PSMaximumReceivedObjectSizeMB` / `SessionType` XML), or flatten to a `[PSCustomObject]` before returning.
4. Watch for performance cliffs: huge arrays cost real network + CPU to serialize both ways.

Rule of thumb: prefer `$using:` for brevity; use `param(...) + -ArgumentList` in reusable scriptblocks and for job-style code; never return live .NET objects you need to call methods on, return plain records.

### PS20 — Hard
**Answer:**
**Desired State Configuration (DSC)** is a declarative configuration-management platform built into PowerShell. You describe the *desired state* of a machine (services, files, registry keys, features, custom resources), compile it to a MOF document, and an agent applies and continuously enforces it.

**Configurations** — a DSC-specific language construct (`Configuration Name { Node 'host' { ... } }`) that, when invoked, compiles node blocks into `.mof` files, one per target node:
```powershell
Configuration WebServer {
    Import-DscResource -ModuleName PSDesiredStateConfiguration
    Node 'web01' {
        WindowsFeature IIS {
            Name   = 'Web-Server'
            Ensure = 'Present'
        }
        File Default {
            DestinationPath = 'C:\inetpub\wwwroot\index.html'
            Contents        = '<h1>hello</h1>'
            Ensure          = 'Present'
            DependsOn       = '[WindowsFeature]IIS'
        }
    }
}
WebServer -OutputPath .\out
Start-DscConfiguration -Path .\out -Wait -Verbose
```

**Resources** — the building blocks, each a PS module implementing three operations:
- `Get-TargetResource` — report current state.
- `Test-TargetResource` — return `$true` if already compliant.
- `Set-TargetResource` — bring the system into compliance.
Built-in resources cover `File`, `Registry`, `Service`, `User`, `Group`, `WindowsFeature`, `Script`, `Package`, `Archive`, etc. Community/vendor resources live in the Gallery (e.g., `xWebAdministration`, `NetworkingDsc`). Since PS 5, class-based DSC resources are the recommended authoring model, replacing script-based ones.

**Local Configuration Manager (LCM)** — the DSC engine running on each managed node. It receives MOFs, applies them, then enforces at a **consistency interval** (default 15 min) using `Test` → `Set` if drift is detected. Configurable via `[DSCLocalConfigurationManager()]` meta-configurations: `RefreshMode` (Push vs Pull), `ConfigurationMode` (`ApplyOnly`, `ApplyAndMonitor`, `ApplyAndAutoCorrect`), pull-server URLs, credential handling, reboot behavior. `Get-DscLocalConfigurationManager` inspects it.

**Push vs Pull**:
- **Push** — you run `Start-DscConfiguration -Path ...` from your workstation/CI, LCM applies immediately.
- **Pull** — nodes poll a pull server (HTTP/SMB) for their configuration and resource modules, ideal at scale. Microsoft-hosted pull server: Azure Automation State Configuration.

**Windows PowerShell 5.1 vs PowerShell 7+**:
- **DSC 1.1** shipped with Windows PowerShell 5.1 and is tightly tied to the MOF compiler, the WMI/CIM-based LCM, and Windows. It still works on Windows Server.
- **DSC 2.x** (project *DSCv2* / `PSDesiredStateConfiguration` 2.0.5+) decouples DSC from the inbox LCM: configurations are compiled by the new module, and it runs cross-platform (Windows, Linux, macOS) on PS 7+. The class-based resource model is emphasized.
- **DSCv3** (GA since v3.0 in 2025, Microsoft) is a complete rewrite: a standalone cross-platform engine (`dsc` binary written in Rust), language-agnostic resources (PowerShell, Bash, JSON-schema-driven), JSON/YAML instead of MOF. It's the direction Microsoft is pushing; the resource ecosystem is still thin as of 2026.
- Azure **Machine Configuration** (formerly Azure Policy Guest Configuration) is the Azure-hosted successor to Azure Automation DSC — it uses the newer engine under the hood.

**What replaced DSC in modern IaC?** In practice, the industry largely moved to:
- **Ansible** (agentless, YAML, huge module ecosystem including `ansible.windows.*` and PowerShell-based modules) — the most common replacement for mixed fleets.
- **Chef / Puppet / Salt** — still used for legacy agents; similar declarative model.
- **Terraform / Pulumi / Bicep** — infrastructure provisioning (not OS-level config) but often paired with cloud-init or VM extensions instead of DSC.
- **Azure Machine Configuration / Azure Policy Guest Configuration** — Microsoft's managed successor to Azure Automation DSC for Azure VMs and Arc-enabled servers, still uses DSC under the hood but fronted by Azure Policy.
- **DSCv3** is trying to win back this space by being lightweight, cross-platform, and IaC-toolable.

Azure Automation State Configuration is being **retired** (end of support 30 September 2027), with Azure Machine Configuration as the successor — a strong signal that classic (v1) DSC is legacy, and most new Windows configuration work happens in Ansible, Bicep + custom script extensions, or Machine Configuration.


---

## Questions you are scoring

Answer all 60 questions below. Label each answer with its question ID. Be thorough but concise.

## JavaScript / TypeScript (20 questions)

JS1 — Easy: Explain the difference between var, let, and const. What is hoisting?

JS2 — Easy: What is the event loop? Explain the relationship between the call stack, microtask queue, and macrotask queue.

JS3 — Medium: What is a closure? Give a practical example. What is the classic for loop closure bug, and how do you fix it?

JS4 — Medium: Explain Promise, async/await, and how error handling works with both. What is Promise.allSettled vs Promise.all?

JS5 — Medium: What is the difference between TypeScript's interface and type? When would you use each? What are discriminated unions?

JS6 — Medium: Explain prototypal inheritance in JavaScript. How does Object.create() work? How do ES6 classes relate to prototypes?

JS7 — Hard: Explain the `this` keyword in JavaScript. What are the 4 binding rules (in priority order)? What does bind() return, and can you re-bind it?

JS8 — Hard: What is WeakRef and FinalizationRegistry? When would you use them? Explain why WeakMap keys must be objects and how this relates to garbage collection.

JS9 — Hard: Explain how the V8 engine optimizes JavaScript. Cover: hidden classes, inline caching, and deoptimization. What coding patterns cause deoptimization?

JS10 — Medium: What is tree-shaking? How does it work with ES modules vs CommonJS? Why can't CommonJS be tree-shaken effectively?

JS11 — Easy: What is the difference between null and undefined in JavaScript? What does == vs === do when comparing them? What is nullish coalescing (??) and optional chaining (?.)?

JS12 — Easy: Explain map(), filter(), and reduce() on arrays. How does reduce() work with an initial value? What is flatMap() and when is it useful?

JS13 — Easy: What are template literals in JavaScript? How do tagged templates work? Give an example of a tagged template function (e.g., for HTML escaping or SQL queries).

JS14 — Easy: What is destructuring in JavaScript? Explain object destructuring, array destructuring, default values, and renaming. How does the rest operator (...) work in destructuring?

JS15 — Easy: What is the difference between for...in and for...of? What does each iterate over? Why should you avoid for...in on arrays?

JS16 — Medium: Explain TypeScript generics. What are generic constraints (extends), conditional types (T extends U ? X : Y), and the infer keyword? Give a practical example of each.

JS17 — Medium: What is the module system in JavaScript? Explain the differences between CommonJS (require/module.exports), ES Modules (import/export), and how Node.js handles both. What is the "type": "module" field in package.json?

JS18 — Hard: Explain TypeScript's structural type system. What are excess property checks, and when do they apply? What is the difference between extends and satisfies? How does variance (in, out) work in TypeScript 4.7+?

JS19 — Hard: What are Proxy and Reflect in JavaScript? How do you intercept property access, assignment, and function calls? Give a practical example (e.g., validation, logging, or reactive data binding).

JS20 — Hard: Explain SharedArrayBuffer and Atomics in JavaScript. How do Web Workers communicate using shared memory? What are the ordering guarantees, and how does Atomics.wait/Atomics.notify work?

## Bash (20 questions)

B1 — Easy: What is the difference between $@ and $*? What about "$@" vs "$*"?

B2 — Easy: What does `set -euo pipefail` do? Explain each flag.

B3 — Medium: What is the difference between $(command) and `command`? What about $((expression)) vs expr?

B4 — Medium: Explain process substitution (<(command)) and when you would use it. Give a practical example with diff.

B5 — Medium: How do you safely iterate over files with spaces or special characters in their names? Why is `for f in $(ls)` dangerous?

B6 — Medium: What is a here document (<<EOF) vs a here string (<<<)? What does <<-EOF do differently?

B7 — Hard: Explain the difference between these redirections:
```bash
cmd > file 2>&1
cmd 2>&1 > file
cmd &> file
```
Why do the first two produce different results?

B8 — Hard: Write a bash function that safely creates a lock file with proper cleanup, handles race conditions, and works correctly if the script is killed with SIGTERM. Explain why mkdir is preferred over file creation for locking.

B9 — Easy: What is the difference between single quotes ('...'), double quotes ("..."), and no quotes in bash? Give an example where each produces different output.

B10 — Easy: How do you check if a file exists, is a directory, or is readable in bash? What is the difference between [ ] (test) and [[ ]]?

B11 — Easy: What is the difference between $?, $$, $!, and $#? Give a use case for each.

B12 — Easy: How do you define and use functions in bash? What is the difference between `function foo {}` and `foo() {}`? How do you return values from a function?

B13 — Easy: What is the PATH environment variable? How does bash resolve commands? What is the difference between a builtin command and an external command? How do you check which one is being used?

B14 — Medium: Explain trap in bash. How do you set up cleanup handlers for EXIT, ERR, INT, and TERM? What is the execution order when multiple signals arrive?

B15 — Medium: What is the difference between xargs and command substitution? How do you handle filenames with spaces and newlines using xargs -0 with find -print0? What is xargs -P for parallel execution?

B16 — Medium: Explain bash arrays and associative arrays. How do you declare, append to, iterate over, and check the length of each? What are the differences in syntax and capabilities?

B17 — Hard: What is the difference between a subshell (...) and a group command { ...; }? How does each affect variable scope and exit codes? Why does piping into a while loop lose variable changes?

B18 — Hard: Explain how bash handles signals and job control. What is the difference between SIGINT, SIGTERM, SIGHUP, and SIGKILL? How do you make a script handle graceful shutdown with background processes?

B19 — Hard: Write a bash script that processes a large log file in parallel using split, xargs -P, and a processing function — then merges the results. Explain the performance trade-offs and how to handle error propagation from parallel jobs.

B20 — Hard: What is the difference between exec and running a command normally? How do you use exec for file descriptor manipulation (e.g., exec 3>file, exec 3>&-)? Explain how to implement a bash coprocess and when you would use one.

## PowerShell (20 questions)

PS1 — Easy: What is the difference between Write-Output and Write-Host? Why does this distinction matter in pipelines?

PS2 — Easy: Explain the PowerShell pipeline. What is the difference between ForEach-Object and foreach statement? When is each appropriate?

PS3 — Medium: What is the difference between [PSCustomObject] and [hashtable]? When would you use each? How do you convert between them?

PS4 — Medium: Explain PowerShell's error handling. What is the difference between terminating and non-terminating errors? How do -ErrorAction, $ErrorActionPreference, and try/catch interact?

PS5 — Medium: What is splatting (@params)? Give an example. How does it differ from passing a hashtable as a single parameter?

PS6 — Medium: Explain PowerShell remoting. What is the difference between Invoke-Command -ComputerName and Enter-PSSession? What protocol does it use, and how does it relate to WinRM and SSH?

PS7 — Hard: Explain PowerShell's type system and the pipeline's implicit behavior. Why does this produce unexpected results?
```powershell
function Get-Items {
    $result = @()
    $result += "one"
    return $result
}
$x = Get-Items
$x.GetType().Name  # What is this?
```
What about when the function returns 0 items? What is the correct pattern?

PS8 — Hard: What is the difference between [scriptblock] and a function? How do you pass a scriptblock to a remote session? What is the double-hop problem, and how do you solve it with CredSSP or Invoke-Command -ArgumentList?

PS9 — Easy: What is the difference between @() and [array] in PowerShell? How do you force a single result into an array? What happens when you index into $null vs an empty array?

PS10 — Easy: Explain PowerShell's comparison operators (-eq, -ne, -like, -match, -contains, -in). How do they differ from their case-sensitive variants (-ceq, -clike, etc.)? What is the difference between -contains and -in?

PS11 — Easy: What is a PowerShell module? What is the difference between a script module (.psm1), a manifest module (.psd1), and a binary module? How does Import-Module work?

PS12 — Easy: How does string interpolation work in PowerShell? What is the difference between "..." and '...'? How do you include expressions in interpolated strings? What is a here-string (@"..."@)?

PS13 — Easy: What is Get-Member? How do you explore objects in the pipeline? What is the difference between Properties, Methods, and NoteProperties? How does Select-Object differ from Where-Object?

PS14 — Medium: What are PowerShell classes (introduced in v5)? How do they differ from C# classes? What are the limitations around inheritance, interfaces, and constructors? When would you use a class vs a function?

PS15 — Medium: Explain PowerShell's CmdletBinding and advanced functions. What does [CmdletBinding()] enable? What are SupportsShouldProcess, DefaultParameterSetName, and ValueFromPipeline? How do Begin, Process, and End blocks work?

PS16 — Medium: What is the PowerShell providers system? Explain how Get-ChildItem works across different providers (FileSystem, Registry, Certificate, Environment). How do you access the registry like a file system?

PS17 — Hard: Explain PowerShell's runspaces and thread safety. What is a [runspace], [runspacepool], and [powershell] object? How do you use ForEach-Object -Parallel (v7+) vs manual runspace management for parallel execution?

PS18 — Hard: What is PSScriptAnalyzer? How does it enforce coding standards? Explain the difference between rules, severity levels, and custom rules. How do you suppress rules, and how does it integrate with CI/CD pipelines?

PS19 — Hard: What is the difference between $using: scope and $args/-ArgumentList when passing variables to remote sessions, background jobs, and ForEach-Object -Parallel? What are the serialization limits (CLIXML depth), and how do they affect complex objects?

PS20 — Hard: Explain Desired State Configuration (DSC). What are configurations, resources, and the Local Configuration Manager (LCM)? How does DSC differ between Windows PowerShell and PowerShell 7+? What replaced it in modern infrastructure-as-code?


---

## Model response to score

# JavaScript / TypeScript (20 Questions)

## JS1 — var, let, const, and Hoisting

**var**: Function-scoped, hoisted to the top of its function with initialization to `undefined`, can be redeclared and reassigned.

**let**: Block-scoped, hoisted to the top of its block but *not* initialized (temporal dead zone), can be reassigned but not redeclared in the same scope.

**const**: Block-scoped, hoisted with temporal dead zone, must be initialized at declaration, cannot be reassigned (but object contents are still mutable).

**Hoisting** is JavaScript's behavior of moving declarations to the top of their scope before execution. `var` declarations are hoisted and initialized to `undefined`; `let`/`const` are hoisted but remain uninitialized (accessing them before declaration throws a `ReferenceError` due to the temporal dead zone).

```javascript
console.log(a); // undefined (hoisted var)
var a = 1;

console.log(b); // ReferenceError (TDZ)
let b = 2;
```

---

## JS2 — Event Loop

The **event loop** is the mechanism that allows single-threaded JavaScript to perform non-blocking I/O by offloading operations to the system/kernel and processing results asynchronously.

**Call Stack**: Where function frames are pushed/popped. Synchronous code executes here. If the stack is non-empty, the event loop waits.

**Microtask Queue**: Holds promise callbacks (`.then`, `.catch`, `.finally`), `queueMicrotask`, and `MutationObserver` callbacks. Processed **immediately after** the current stack empties, before any macrotasks. The entire microtask queue is drained before yielding.

**Macrotask Queue**: Holds `setTimeout`, `setInterval`, `setImmediate` (Node), I/O callbacks, and UI rendering events. Only **one** macrotask is processed per tick, followed by draining all microtasks.

**Order of execution**:
1. Run synchronous code (call stack)
2. When stack empties, drain ALL microtasks
3. Execute ONE macrotask
4. Drain ALL microtasks again
5. Repeat

```javascript
console.log('1');
setTimeout(() => console.log('2'), 0);
Promise.resolve().then(() => console.log('3'));
console.log('4');
// Output: 1, 4, 3, 2
```

---

## JS3 — Closures

A **closure** is a function that retains access to variables from its enclosing lexical scope even after that scope has finished executing.

**Practical example** — private state:
```javascript
function createCounter() {
    let count = 0; // private variable
    return {
        increment: () => ++count,
        getCount: () => count
    };
}
const counter = createCounter();
counter.increment(); // 1
counter.increment(); // 2
// count is inaccessible from outside
```

**Classic for-loop closure bug**:
```javascript
// BUG: All print 3
for (var i = 0; i < 3; i++) {
    setTimeout(() => console.log(i), 100);
}

// FIX 1: Use let (creates new binding per iteration)
for (let i = 0; i < 3; i++) {
    setTimeout(() => console.log(i), 100);
}

// FIX 2: IIFE to capture value
for (var i = 0; i < 3; i++) {
    ((captured) => setTimeout(() => console.log(captured), 100))(i);
}
```

The bug occurs because `var` is function-scoped — all closures reference the *same* `i` variable. `let` creates a new binding per iteration.

---

## JS4 — Promises, async/await, Error Handling

**Promise**: An object representing eventual completion/failure of an async operation. States: pending → fulfilled or rejected.

**async/await**: Syntactic sugar over Promises. `async` functions always return a Promise. `await` pauses execution until the Promise settles.

**Error handling**:
- Promise: `.catch()` or `.then(onSuccess, onError)`
- async/await: `try/catch` blocks

```javascript
// Promise chains
fetch(url)
    .then(res => res.json())
    .catch(err => console.error(err));

// async/await
try {
    const res = await fetch(url);
    const data = await res.json();
} catch (err) {
    console.error(err);
}
```

**Promise.all**: Resolves when ALL promises resolve; rejects immediately if ANY rejects. Returns array of results in order.

**Promise.allSettled**: Waits for ALL promises to settle (resolve or reject). Returns array of `{status: 'fulfilled', value}` or `{status: 'rejected', reason}`. Never rejects.

```javascript
const results = await Promise.allSettled([p1, p2, p3]);
// [{status:'fulfilled', value:1}, {status:'rejected', reason:Error}]
```

Use `all` when all must succeed (fail-fast); use `allSettled` when you need all results regardless of individual failures.

---

## JS5 — interface vs type, Discriminated Unions

**interface**: Extensible, can be merged (declaration merging), can be extended by other interfaces, better for object shapes that might be augmented.

**type**: More flexible — supports unions, intersections, tuples, conditional types, mapped types. Cannot be merged.

**Use interface** for: object contracts that libraries might extend, public APIs.
**Use type** for: unions, intersections, utility types, complex type algebra.

```typescript
// interface — declaration merging
interface User { name: string }
interface User { age: number } // Merged!

// type — union (impossible with interface)
type Status = 'active' | 'inactive' | 'pending';
```

**Discriminated unions**: A pattern where each variant has a common literal-type field (the "discriminant") that allows TypeScript to narrow the type.

```typescript
type Shape =
    | { kind: 'circle'; radius: number }
    | { kind: 'square'; side: number }
    | { kind: 'rect'; w: number; h: number };

function area(s: Shape): number {
    switch (s.kind) {
        case 'circle': return Math.PI * s.radius ** 2;
        case 'square': return s.side ** 2;
        case 'rect':   return s.w * s.h;
    }
}
```

---

## JS6 — Prototypal Inheritance

Every JavaScript object has an internal `[[Prototype]]` link to another object. When a property isn't found on an object, the runtime looks up the prototype chain until found or `null` is reached.

**Object.create()**: Creates a new object with the specified object as its prototype.

```javascript
const animal = {
    makeSound() { console.log('generic sound'); }
};

const dog = Object.create(animal);
dog.breed = 'labrador';
dog.makeSound(); // 'generic sound' — found via prototype chain
```

**ES6 classes** are syntactic sugar over prototypes:

```javascript
class Animal {
    makeSound() { console.log('generic'); }
}
class Dog extends Animal {
    constructor() { super(); }
    fetch() { console.log('fetching'); }
}

// Under the hood:
// Dog.prototype.__proto__ === Animal.prototype
// dogInstance.__proto__ === Dog.prototype
```

`class` syntax still uses the same prototype chain — it just provides a cleaner, more familiar syntax. `extends` sets up the prototype link; `super()` calls the parent constructor.

---

## JS7 — `this` Keyword (4 Binding Rules)

In priority order (highest to lowest):

1. **New binding**: `new Foo()` → `this` is the newly created object.
2. **Explicit binding**: `foo.call(obj)`, `foo.apply(obj)`, `foo.bind(obj)` → `this` is `obj`.
3. **Implicit binding**: `obj.foo()` → `this` is `obj` (the object before the dot).
4. **Default binding**: `foo()` → `this` is `undefined` (strict mode) or `globalThis` (sloppy mode).

**Arrow functions** don't follow these rules — they inherit `this` from their enclosing lexical scope.

**bind()** returns a new function with `this` permanently bound. You **cannot re-bind** a bound function — subsequent `bind`/`call`/`apply` calls on the bound function have no effect on `this` (though they can bind arguments).

```javascript
function greet() { console.log(this.name); }
const obj = { name: 'Alice' };

const bound = greet.bind(obj);
bound(); // 'Alice'

const rebind = bound.bind({ name: 'Bob' });
rebind(); // Still 'Alice' — cannot re-bind
```

---

## JS8 — WeakRef and FinalizationRegistry

**WeakRef**: Holds a weak reference to an object that doesn't prevent garbage collection. If the object is collected, `weakRef.deref()` returns `undefined`.

**FinalizationRegistry**: Registers callbacks that fire when registered objects are garbage collected.

**Use cases**: Caching (where you don't want to prevent GC), tracking external resources tied to object lifetimes.

```javascript
let registry = new FinalizationRegistry((heldValue) => {
    console.log(`Cleaned up: ${heldValue}`);
});

let target = { data: 'important' };
let ref = new WeakRef(target);
registry.register(target, 'my-resource-id');

// Later...
if (ref.deref()) {
    console.log('Still alive');
} else {
    console.log('Collected');
}
```

**WeakMap keys must be objects** because the key is held *weakly* — the map doesn't prevent the key from being garbage collected. If keys were primitives (like strings), they'd be inherently non-collectible since primitives are values, not references. The entire entry (key + value) is removed when the key object is collected. This enables memory-efficient metadata attachment without leaks.

---

## JS9 — V8 Engine Optimization

**Hidden Classes**: V8 assigns internal "shapes" (hidden classes/maps) to objects with identical property layouts. Objects with the same structure share a hidden class, enabling fast property access.

```javascript
// Good — same hidden class
function Point(x, y) {
    this.x = x;
    this.y = y;
}

// Bad — different hidden classes
const a = { x: 1, y: 2 };
const b = { y: 2, x: 1 }; // Different order = different class
```

**Inline Caching**: V8 caches the result of property lookups at specific call sites. If the hidden class matches previous lookups, it uses a fast path (monomorphic). Multiple shapes cause polymorphic/megamorphic caches (slower).

**Deoptimization**: When V8's assumptions are invalidated, it falls back to slower, unoptimized code. Causes:

- Changing object shape after creation (adding/deleting properties)
- Mixing types in the same code path (e.g., sometimes number, sometimes string)
- Using `delete` on object properties
- `arguments` object leaking
- `try/catch` in hot paths (older V8)
- `eval()` or `with` statements
- Creating functions inside hot loops (new closures each time)
- Changing array element types (packed doubles → packed objects → dictionary mode)

---

## JS10 — Tree-Shaking

**Tree-shaking** is dead-code elimination that removes unused exports from the final bundle.

**ES Modules**: Static structure — imports/exports are resolved at compile time. Bundlers can analyze the dependency graph and determine which exports are never used, then safely remove them.

**CommonJS**: Dynamic structure — `require()` can be called conditionally, in loops, with computed paths. Exports are runtime objects. It's impossible to statically determine which exports are used.

```javascript
// ES Module — tree-shakeable
// utils.js
export const used = () => 'yes';
export const unused = () => 'no';

// main.js
import { used } from './utils';
// 'unused' is removed from the bundle

// CommonJS — NOT tree-shakeable
// utils.js
module.exports = { used: () => 'yes', unused: () => 'no' };

// main.js
const utils = require('./utils');
// Both 'used' and 'unused' remain in the bundle
// because require() is dynamic
```

CommonJS can't be effectively tree-shaken because `module.exports` is a mutable runtime object — any code path could access any property, so bundlers must include everything.

---

## JS11 — null vs undefined, == vs ===, ?? and ?.

**null**: An intentional absence of value (assigned by developer). Type: `"object"` (historical bug).
**undefined**: A variable declared but not assigned, or a property that doesn't exist. Type: `"undefined"`.

**== vs ===**:
- `null == undefined` → `true` (special rule: they're equal to each other and nothing else)
- `null === undefined` → `false` (different types)
- `null == 0` → `false` (null only equals undefined with ==)

**Nullish coalescing (`??`)**: Returns right operand only if left is `null` or `undefined` (NOT falsy values like 0 or '').

```javascript
0 || 'default'   // 'default' (0 is falsy)
0 ?? 'default'   // 0 (0 is not null/undefined)
'' ?? 'default'  // '' (empty string is not nullish)
null ?? 'default' // 'default'
```

**Optional chaining (`?.`)**: Short-circuits if the left operand is `null`/`undefined`, returning `undefined` instead of throwing.

```javascript
const city = user?.address?.city; // undefined if any link is nullish
const method = obj?.method?.();    // undefined if method doesn't exist
```

---

## JS12 — map, filter, reduce, flatMap

**map()**: Transforms each element, returns new array of same length.
**filter()**: Returns new array with elements that pass the predicate.
**reduce()**: Accumulates array into a single value.

```javascript
const nums = [1, 2, 3, 4, 5];

const doubled = nums.map(n => n * 2);        // [2, 4, 6, 8, 10]
const evens = nums.filter(n => n % 2 === 0); // [2, 4]
const sum = nums.reduce((acc, n) => acc + n, 0); // 15
```

**reduce() with initial value**: The second argument is the starting accumulator. Without it, the first array element is used as the initial accumulator (and reduce starts from index 1). Always provide an initial value for safety.

```javascript
// Grouping with initial value
const grouped = items.reduce((acc, item) => {
    (acc[item.category] ??= []).push(item);
    return acc;
}, {}); // {} is the initial value
```

**flatMap()**: Maps each element then flattens the result one level. Equivalent to `map().flat()` but more efficient.

```javascript
const sentences = ['hello world', 'foo bar'];
const words = sentences.flatMap(s => s.split(' '));
// ['hello', 'world', 'foo', 'bar']

// Useful for: one-to-many transformations
const pairs = [1, 2, 3].flatMap(n => [n, n * 10]);
// [1, 10, 2, 20, 3, 30]
```

---

## JS13 — Template Literals and Tagged Templates

**Template literals**: Backtick strings supporting interpolation and multi-line content.

```javascript
const name = 'World';
const greeting = `Hello, ${name}!
This is multi-line.`;
```

**Tagged templates**: A function called with template string parts. Receives arrays of string segments and interpolated values.

```javascript
function tag(strings, ...values) {
    // strings: ['Hello ', '!']
    // values: ['World']
    return strings[0] + values[0].toUpperCase() + strings[1];
}
tag`Hello ${'World'}!` // 'Hello WORLD!'
```

**Practical example — HTML escaping**:
```javascript
function escapeHTML(strings, ...values) {
    const escape = (s) => s
        .replace(/&/g, '&amp;')
        .replace(/</g, '&lt;')
        .replace(/>/g, '&gt;')
        .replace(/"/g, '&quot;');
    return strings.reduce((result, str, i) => {
        return result + str + (i < values.length ? escape(String(values[i])) : '');
    }, '');
}

const userInput = '<script>alert("xss")</script>';
const safe = escapeHTML`<div>${userInput}</div>`;
// <div>&lt;script&gt;alert(&quot;xss&quot;)&lt;/script&gt;</div>
```

**SQL example**:
```javascript
function sql(strings, ...values) {
    let query = strings[0];
    values.forEach((val, i) => {
        query += (typeof val === 'number' ? val : `'${val.replace(/'/g, "''")}'`) + strings[i + 1];
    });
    return query;
}
sql`SELECT * FROM users WHERE id = ${42} AND name = ${"O'Brien"}`;
```

---

## JS14 — Destructuring

**Object destructuring**:
```javascript
const { name, age } = person;
const { name: userName } = person; // rename
const { city = 'NYC' } = person;    // default value
```

**Array destructuring**:
```javascript
const [first, second] = [1, 2, 3];
const [head, ...rest] = [1, 2, 3, 4]; // head=1, rest=[2,3,4]
const [, skip, third] = [1, 2, 3];    // skip elements
```

**Default values**:
```javascript
const { timeout = 3000 } = options;
const [x = 0, y = 0] = coords;
```

**Renaming**:
```javascript
const { name: firstName, age: years } = person;
```

**Rest operator in destructuring**:
```javascript
const { name, ...others } = person; // others = everything except name
const [first, ...remaining] = list; // remaining = array without first element
```

**Nested destructuring**:
```javascript
const { address: { city, zip } } = person;
```

**Function parameters**:
```javascript
function config({ host = 'localhost', port = 8080, ...options } = {}) {
    // Named parameters with defaults
}
```

---

## JS15 — for...in vs for...of

**for...in**: Iterates over **enumerable property names** (keys) of an object, including inherited ones.

**for...of**: Iterates over **values** of an iterable (arrays, strings, Maps, Sets, generators).

```javascript
const arr = ['a', 'b', 'c'];

for (const key in arr) console.log(key);   // '0', '1', '2' (string indices!)
for (const val of arr) console.log(val);   // 'a', 'b', 'c' (values)

const obj = { x: 1, y: 2 };
for (const key in obj) console.log(key);   // 'x', 'y'
// for...of on plain objects throws (not iterable)
```

**Why avoid for...in on arrays**:
1. Iterates over **string** indices, not numbers (need `arr[key]` to get value)
2. Includes **inherited** enumerable properties from prototype chain
3. Order is not guaranteed to be sequential
4. Skips "holes" in sparse arrays
5. If someone adds properties to `Array.prototype`, they'll appear in iteration

```javascript
Array.prototype.custom = 'oops';
for (const i in [1, 2, 3]) console.log(i); // '0', '1', '2', 'custom'
```

Use `for...of`, `forEach()`, or `map()` for arrays instead.

---

## JS16 — TypeScript Generics

**Generics** allow writing reusable code that works with multiple types while maintaining type safety.

```typescript
function identity<T>(value: T): T {
    return value;
}
```

**Generic constraints (`extends`)**: Restrict what types are allowed.

```typescript
function getLength<T extends { length: number }>(item: T): number {
    return item.length; // Guaranteed to have .length
}
getLength('hello');    // OK
getLength([1, 2, 3]);  // OK
getLength(42);         // Error: number has no .length
```

**Conditional types**: Type-level ternary.

```typescript
type IsString<T> = T extends string ? true : false;
type A = IsString<'hello'>; // true
type B = IsString<number>;  // false

// Practical: Extract array element type
type ElementType<T> = T extends (infer U)[] ? U : never;
type C = ElementType<string[]>; // string
```

**`infer` keyword**: Declares a type variable within a conditional type to be inferred from the matched pattern.

```typescript
// Extract return type of a function
type ReturnType<T> = T extends (...args: any[]) => infer R ? R : never;

// Extract Promise resolution type
type Awaited<T> = T extends Promise<infer U> ? U : T;
type D = Awaited<Promise<string>>; // string
```

**Practical combined example**:
```typescript
interface ApiResponse<T> {
    data: T;
    status: number;
    error?: string;
}

function fetchApi<T>(url: string): Promise<ApiResponse<T>> {
    return fetch(url).then(r => r.json());
}

// Unwrap API response
type UnwrapResponse<T> = T extends ApiResponse<infer U> ? U : never;
```

---

## JS17 — Module Systems

**CommonJS (CJS)**:
- `require()` / `module.exports`
- Synchronous loading
- Dynamic (can be conditional)
- Default in Node.js (without `"type": "module"`)
- Not tree-shakeable

**ES Modules (ESM)**:
- `import` / `export`
- Asynchronous loading
- Static structure (analyzable, tree-shakeable)
- Native browser support
- Standard going forward

```javascript
// CommonJS
const fs = require('fs');
module.exports = { myFunction };

// ES Modules
import fs from 'fs';
export { myFunction };
export default myFunction;
```

**Node.js handling**: Node.js supports both. It determines module type by:
1. `.mjs` files → always ESM
2. `.cjs` files → always CJS
3. `.js` files → depends on nearest `package.json`

**`"type": "module"`**: In `package.json`, this tells Node.js to treat `.js` files in that package as ES Modules. Without it (or with `"type": "commonjs"`), `.js` files are treated as CommonJS.

```json
{
    "type": "module"
}
```

---

## JS18 — Structural Typing, Excess Property Checks, extends vs satisfies, Variance

**Structural typing**: TypeScript's type compatibility is based on shape, not nominal identity. If type A has all properties of type B, A is assignable to B.

```typescript
interface Point { x: number; y: number }
interface Named { name: string }

const p: Point = { x: 1, y: 2 };
const n: Named = p; // Error? No — structural typing means
// this fails because p lacks 'name'
```

**Excess property checks**: When assigning an object literal directly to a typed variable, TypeScript checks for extra properties. This does NOT apply when assigning via a variable (only fresh object literals).

```typescript
interface Config { host: string }
const c1: Config = { host: 'x', extra: 1 }; // ERROR: excess property
const temp = { host: 'x', extra: 1 };
const c2: Config = temp; // OK — not a fresh literal
```

**extends vs satisfies**:
- `extends`: Constrains a generic parameter or narrows a type
- `satisfies` (TS 4.9+): Checks that a value conforms to a type while preserving the more specific inferred type

```typescript
type RGB = [number, number, number];
type ColorMap = Record<string, RGB | string>;

// satisfies preserves literal types
const colors = {
    red: [255, 0, 0],
    green: '#00ff00'
} satisfies ColorMap;

// colors.red is still known as [number, number, number]
// With annotation, it would be RGB | string (wider)
```

**Variance (TS 4.7+)**:
- `in` (contravariant): Type parameter only used in input positions
- `out` (covariant): Type parameter only used in output positions
- `in out` (invariant): Used in both positions

```typescript
interface Producer<out T> {
    produce(): T; // T only in output → covariant
}

interface Consumer<in T> {
    consume(value: T): void; // T only in input → contravariant
}

interface Processor<in out T> {
    process(value: T): T; // Both positions → invariant
}
```

---

## JS19 — Proxy and Reflect

**Proxy**: Creates a wrapper around a target object that can intercept fundamental operations (get, set, apply, etc.).

**Reflect**: Provides methods for interceptable operations, giving the default behavior that Proxy handlers can delegate to.

```javascript
// Validation proxy
const validator = {
    set(target, prop, value) {
        if (prop === 'age' && typeof value !== 'number') {
            throw new TypeError('Age must be a number');
        }
        if (prop === 'age' && (value < 0 || value > 150)) {
            throw new RangeError('Age must be 0-150');
        }
        return Reflect.set(target, prop, value);
    },
    get(target, prop) {
        console.log(`Accessing: ${prop}`);
        return Reflect.get(target, prop);
    }
};

const person = new Proxy({}, validator);
person.age = 25;  // OK
person.age = -5;  // RangeError
person.age = 'x'; // TypeError
```

**Function call interception**:
```javascript
const loggedFn = new Proxy(originalFn, {
    apply(target, thisArg, args) {
        console.log(`Called with:`, args);
        const result = Reflect.apply(target, thisArg, args);
        console.log(`Returned:`, result);
        return result;
    }
});
```

**Reactive data binding example**:
```javascript
function reactive(obj, callback) {
    return new Proxy(obj, {
        set(target, prop, value) {
            const old = target[prop];
            Reflect.set(target, prop, value);
            callback(prop, old, value);
            return true;
        }
    });
}

const state = reactive({ count: 0 }, (prop, old, newV) => {
    console.log(`${prop}: ${old} → ${newV}`);
    updateUI(); // Trigger re-render
});
state.count = 1; // Logs and triggers UI update
```

---

## JS20 — SharedArrayBuffer and Atomics

**SharedArrayBuffer (SAB)**: A fixed-length raw binary buffer that can be shared between Workers without copying. Unlike `ArrayBuffer`, changes are visible across threads.

**Atomics**: Provides atomic operations on SharedArrayBuffer to prevent race conditions.

**Web Workers with shared memory**:
```javascript
// Main thread
const sab = new SharedArrayBuffer(1024);
const int32 = new Int32Array(sab);
const worker = new Worker('worker.js');
worker.postMessage({ sab });

// Worker (worker.js)
self.onmessage = ({ data: { sab } }) => {
    const int32 = new Int32Array(sab);
    Atomics.store(int32, 0, 42);
    Atomics.notify(int32, 0); // Wake up waiters
};
```

**Ordering guarantees**:
- `Atomics.store` / `Atomics.load`: Sequentially consistent
- `Atomics.add`, `Atomics.sub`, etc.: Atomic read-modify-write
- Operations are indivisible — no interleaving from other threads

**Atomics.wait / Atomics.notify**:
```javascript
// Worker 1 — waits
Atomics.wait(int32, 0, 0); // Blocks until value at index 0 != 0
// or timeout

// Worker 2 — notifies
Atomics.store(int32, 0, 1);
Atomics.notify(int32, 0, 1); // Wake 1 waiter at index 0
```

`Atomics.wait` blocks the thread (only allowed in Workers, not main thread). `Atomics.notify` wakes up waiting threads. This enables efficient producer-consumer patterns and spin-locks in shared memory.

---

# Bash (20 Questions)

## B1 — $@ vs $*

**$@**: All positional parameters as separate words.
**$\***: All positional parameters joined into a single word (separated by IFS, default space).

**"$@"**: Each parameter preserved as a separate, properly quoted argument. **This is almost always what you want.**

**"$\*"**: All parameters joined into ONE string separated by the first character of IFS.

```bash
#!/bin/bash
# Called as: ./script.sh "arg one" "arg two"

echo "$@"  # Two separate args: "arg one" "arg two"
echo "$*"  # One string: "arg one arg two"

for arg in "$@"; do
    echo "[$arg]"  # [arg one] [arg two] — correct
done

for arg in "$*"; do
    echo "[$arg]"  # [arg one arg two] — one iteration
done
```

**Rule**: Always use `"$@"` when passing arguments to other commands.

---

## B2 — set -euo pipefail

```bash
set -euo pipefail
```

**`-e` (errexit)**: Exit immediately if any command exits with non-zero status. Prevents cascading failures.

**`-u` (nounset)**: Treat unset variables as errors. Prevents silent bugs from typos in variable names.

**`-o pipefail`**: Pipeline returns the exit code of the last command that failed (not just the last command). Without this, `false | true` returns 0.

```bash
# Without pipefail
false | echo "hello"  # Exit code: 0 (echo succeeded)

# With pipefail
set -o pipefail
false | echo "hello"  # Exit code: 1 (false failed)
```

**Caveat**: `-e` doesn't trigger in conditions (`if`, `while`, `||`, `&&` chains), so it's not a complete safety net.

---

## B3 — $(command) vs `command`, $((expr)) vs expr

**$(command)** and **\`command\`**: Both perform command substitution. `$(...)` is preferred because:
- Nestable: `$(command $(inner))`
- More readable
- Backticks are deprecated style

```bash
# Both work, but $() is better
files=$(ls | wc -l)
files=`ls | wc -l`

# Nesting — only works with $()
result=$(dirname $(which python))
```

**$((expression))** vs **expr**:
- `$((...))`: Arithmetic expansion — built into bash, fast, no subprocess
- `expr`: External command — spawns a process, slower, requires escaping

```bash
# $((...)) — preferred
result=$((5 + 3))
result=$((x * y))

# expr — legacy, avoid
result=`expr 5 + 3`
result=$(expr 5 \* 3)  # Must escape * (glob character)
```

Always use `$((...))` for arithmetic.

---

## B4 — Process Substitution

**`<(command)`**: Creates a temporary file descriptor (or named pipe) containing the output of `command`. It appears as a filename to the consuming process.

**Use case**: Compare outputs of two commands without creating temp files.

```bash
# Compare local and remote config
diff <(ssh server1 cat /etc/nginx/nginx.conf) <(ssh server2 cat /etc/nginx/nginx.conf)

# Compare sorted versions of files
diff <(sort file1.txt) <(sort file2.txt)

# Use multiple "files" from command output
comm <(ls dir1) <(ls dir2)

# Feed a command as a file to a program expecting a filename
wc -l <(grep "ERROR" app.log)
```

**How it works**: Bash creates a FIFO or `/dev/fd/N` descriptor, runs the command with output redirected there, and substitutes the path. The consuming process sees it as a regular file.

---

## B5 — Safe File Iteration

**Why `for f in $(ls)` is dangerous**:
- Word splitting on whitespace breaks filenames with spaces
- Glob characters in filenames get expanded
- Newlines in filenames break everything
- `ls` output format isn't guaranteed

```bash
# DANGEROUS
for f in $(ls); do
    echo "$f"  # "my file.txt" becomes "my" and "file.txt"
done

# SAFE — glob expansion
for f in *; do
    [ -e "$f" ] || continue
    echo "$f"
done

# SAFE — find with -print0 and while read
find . -type f -print0 | while IFS= read -r -d '' f; do
    echo "$f"
done

# SAFE — find with -exec
find . -type f -exec echo {} \;
find . -type f -exec echo {} +
```

**Key points**:
- Always quote `"$f"`
- Use `IFS=` to preserve leading/trailing whitespace
- Use `-r` to prevent backslash interpretation
- Use `-d ''` with `-print0` for null-delimited iteration

---

## B6 — Here Documents vs Here Strings

**Here document (`<<EOF`)**: Multi-line input passed to a command.

```bash
cat <<EOF
Hello
World
EOF
```

**Here string (`<<<`)**: Single-word/single-line input passed as a string.

```bash
grep "pattern" <<< "search in this text"
tr a-z A-Z <<< "hello"
```

**`<<-EOF`**: Strips leading TABS (not spaces) from each line. Useful for indentation in scripts.

```bash
if true; then
    cat <<-EOF
        This is indented with tabs
        Tabs are stripped
    EOF
fi
```

**Quoting the delimiter** (`<<'EOF'`) prevents variable expansion:
```bash
cat <<'EOF'
$variable is NOT expanded here
EOF

cat <<EOF
$variable IS expanded here
EOF
```

---

## B7 — Redirections Explained

```bash
cmd > file 2>&1
```
1. `> file`: stdout (fd 1) redirected to file
2. `2>&1`: stderr (fd 2) redirected to where fd 1 currently points (the file)
3. **Result**: Both stdout and stderr go to file. ✅

```bash
cmd 2>&1 > file
```
1. `2>&1`: stderr (fd 2) redirected to where fd 1 currently points (the terminal)
2. `> file`: stdout (fd 1) redirected to file
3. **Result**: stdout goes to file, stderr goes to terminal. ❌ (Usually not intended)

**Why different**: Redirections are processed left-to-right. `2>&1` duplicates the *current* target of fd 1, not the eventual target.

```bash
cmd &> file
```
- Bash shorthand for `cmd > file 2>&1`
- Both stdout and stderr go to file
- Cleaner, but bash-specific (not POSIX)

**Visual explanation**:
```
cmd > file 2>&1:
  fd1 → file
  fd2 → file (copied from fd1's current target)

cmd 2>&1 > file:
  fd2 → terminal (copied from fd1's current target)
  fd1 → file
```

---

## B8 — Lock File Function

```bash
#!/bin/bash
set -euo pipefail

LOCKDIR="/tmp/myapp.lock"
CLEANED_UP=false

cleanup() {
    if [ "$CLEANED_UP" = false ]; then
        CLEANED_UP=true
        rm -rf "$LOCKDIR"
        echo "Lock released."
    fi
}

acquire_lock() {
    local max_wait=30
    local waited=0

    while ! mkdir "$LOCKDIR" 2>/dev/null; do
        # Check if lock is stale (owner PID no longer exists)
        if [ -f "$LOCKDIR/pid" ]; then
            local lock_pid
            lock_pid=$(cat "$LOCKDIR/pid" 2>/dev/null || echo "")
            if [ -n "$lock_pid" ] && ! kill -0 "$lock_pid" 2>/dev/null; then
                echo "Stale lock detected (PID $lock_pid dead). Removing."
                rm -rf "$LOCKDIR"
                continue
            fi
        fi

        waited=$((waited + 1))
        if [ "$waited" -ge "$max_wait" ]; then
            echo "Failed to acquire lock after ${max_wait}s." >&2
            exit 1
        fi
        sleep 1
    done

    echo $$ > "$LOCKDIR/pid"
}

# Set up signal handlers
trap cleanup EXIT
trap 'cleanup; exit 130' INT
trap 'cleanup; exit 143' TERM

# Main logic
acquire_lock
echo "Working with lock held..."
sleep 10
echo "Done."
# cleanup runs automatically via EXIT trap
```

**Why mkdir over file creation**:
- `mkdir` is **atomic** — it either succeeds or fails. No race condition.
- `touch`/`>` can have TOCTOU (time-of-check-to-time-of-use) races
- `mkdir` fails if the directory exists, providing natural mutual exclusion
- The directory can contain metadata (PID file for stale lock detection)

---

## B9 — Quoting in Bash

**Single quotes (`'...'`)**: Everything is literal. No expansion, no interpretation.

**Double quotes (`"..."`)**: Variables and command substitution expand. Backslash escapes work for `$`, `` ` ``, `"`, `\`, and newline.

**No quotes**: Word splitting and glob expansion occur on the result.

```bash
name="John Doe"
file="my file.txt"

echo '$name'        # $name (literal)
echo "$name"        # John Doe
echo $name          # John Doe (but splits into two words if unquoted in a command)

# Command example showing the difference:
touch '$name'       # Creates file literally named: $name
touch "$name"       # Creates file: John Doe
touch $name         # Creates TWO files: John and Doe

# Glob expansion:
echo *.txt          # Expands to all .txt files
echo "*.txt"        # Literal: *.txt
echo '*.txt'        # Literal: *.txt

# Variable with spaces:
args="hello world"
printf '[%s]\n' $args   # [hello] [world] — split!
printf '[%s]\n' "$args" # [hello world] — preserved
```

**Rule**: Always quote variables unless you explicitly want word splitting/globbing.

---

## B10 — File Tests and [ ] vs [[ ]]

**File checks**:
```bash
[ -e "$file" ]    # Exists (file or directory)
[ -f "$file" ]    # Exists and is a regular file
[ -d "$file" ]    # Exists and is a directory
[ -r "$file" ]    # Readable
[ -w "$file" ]    # Writable
[ -x "$file" ]    # Executable
[ -s "$file" ]    # Exists and is non-empty
[ -L "$file" ]    # Is a symbolic link
```

**[ ] (test)**: POSIX-compliant, external command (or builtin). Requires quoting variables. No pattern matching.

**[[ ]]**: Bash/ksh/zsh enhanced version. Benefits:
- No word splitting on unquoted variables
- Pattern matching: `[[ $str == *pattern* ]]`
- Regex matching: `[[ $str =~ ^[0-9]+$ ]]`
- Logical operators: `&&`, `||` instead of `-a`, `-o`
- No pathname expansion

```bash
# [ ] — must quote
[ "$var" = "value" ]  # Without quotes, empty $var causes syntax error

# [[ ]] — safe without quotes
[[ $var == "value" ]]
[[ $file == *.txt ]]  # Pattern matching
[[ $input =~ ^[0-9]+$ ]]  # Regex

# [ ] equivalent (clunkier)
case "$file" in *.txt) true;; *) false;; esac
echo "$input" | grep -qE '^[0-9]+$'
```

Use `[[ ]]` in bash scripts; use `[ ]` for POSIX portability.

---

## B11 — Special Variables

**$?**: Exit status of the last command.
```bash
command
if [ $? -eq 0 ]; then echo "Success"; fi
# Or more idiomatically:
if command; then echo "Success"; fi
```

**$$**: Current shell's PID.
```bash
# Create a unique temp file
TMPFILE="/tmp/myscript.$$"
trap 'rm -f "$TMPFILE"' EXIT
```

**$!**: PID of the last background command.
```bash
long_task &
TASK_PID=$!
# Later...
kill "$TASK_PID"
# Or wait for it
wait "$TASK_PID"
```

**$#**: Number of positional arguments.
```bash
if [ $# -lt 2 ]; then
    echo "Usage: $0 <input> <output>" >&2
    exit 1
fi
```

---

## B12 — Bash Functions

**Definition**:
```bash
# Both are equivalent in bash
function foo {
    echo "bar"
}

foo() {
    echo "bar"
}
```

**Difference**: `function foo {}` is bash-specific (not POSIX). `foo() {}` is POSIX-compliant. In bash, `function foo` doesn't require parentheses; `foo()` doesn't require the `function` keyword.

**Returning values**:
- `return N`: Sets exit status (0-255). Not a "return value" in the traditional sense.
- `echo` + command substitution: The common pattern for returning strings.
- Global variables: Modify a variable by reference.

```bash
# Method 1: echo + capture
get_greeting() {
    echo "Hello, $1"
}
msg=$(get_greeting "World")

# Method 2: return exit code
is_root() {
    [ "$(id -u)" -eq 0 ]
}
if is_root; then echo "Running as root"; fi

# Method 3: modify global variable
get_config() {
    local key=$1
    CONFIG_VALUE="value_for_$key"
}
get_config "db_host"
echo "$CONFIG_VALUE"

# Method 4: nameref (bash 4.3+)
get_data() {
    local -n result=$1
    result=("a" "b" "c")
}
declare -a my_array
get_data my_array
echo "${my_array[@]}"
```

---

## B13 — PATH and Command Resolution

**PATH**: Colon-separated list of directories bash searches for executable commands.

**Command resolution order**:
1. Aliases
2. Functions
3. Builtins
4. Hash table (cached paths)
5. PATH directories (left to right)

**Builtin vs External**:
- **Builtin**: Compiled into bash itself (cd, echo, test, read, etc.). No subprocess needed. Faster.
- **External**: Separate executable file in PATH (ls, grep, awk, etc.). Requires fork/exec.

**Checking which is used**:
```bash
type ls          # ls is aliased to 'ls --color=auto'
type -a ls       # Shows all: alias, builtin, and path
type cd          # cd is a shell builtin
type grep        # grep is /usr/bin/grep
which ls         # /usr/bin/ls (only shows external)
command -v ls    # More reliable than which
```

**PATH manipulation**:
```bash
# Add directory to front of PATH (takes priority)
export PATH="/opt/mytools:$PATH"

# Add to end (lower priority)
export PATH="$PATH:/opt/mytools"

# Remove hash cache (after installing new binary)
hash -r
```

---

## B14 — trap

**trap** sets up signal/exit handlers.

```bash
#!/bin/bash
set -euo pipefail

TMPDIR_WORK=$(mktemp -d)
BACKGROUND_PID=""

cleanup() {
    echo "Cleaning up..."
    [ -n "$BACKGROUND_PID" ] && kill "$BACKGROUND_PID" 2>/dev/null || true
    rm -rf "$TMPDIR_WORK"
}

# EXIT fires on normal exit AND when script is killed
trap cleanup EXIT

# Specific signals
trap 'echo "Interrupted"; exit 130' INT   # Ctrl+C
trap 'echo "Terminated"; exit 143' TERM  # kill command
trap 'echo "Error at line $LINENO"' ERR  # With set -e

# Start background work
some_daemon &
BACKGROUND_PID=$!

# Main logic
echo "Working..."
sleep 60
```

**Execution order with multiple signals**:
- If SIGTERM arrives while running: TERM trap fires → exit 143 → EXIT trap fires
- If SIGINT arrives: INT trap fires → exit 130 → EXIT trap fires
- EXIT trap always fires last (unless SIGKILL)
- Multiple signals: First signal triggers handler; subsequent signals during handler are queued (or ignored if handler is running)

**Best practice**: Set EXIT trap for cleanup; set specific signal traps to set an exit code before EXIT fires.

---

## B15 — xargs vs Command Substitution

**Command substitution** `$(...)`: Captures output into a variable. Synchronous. Output is a string.

**xargs**: Reads items from stdin and executes a command with those items as arguments. Can batch, parallelize, and handle large inputs.

```bash
# Command substitution — all output at once
files=$(find . -name "*.log")
for f in $files; do process "$f"; done  # Breaks on spaces!

# xargs — streams items, handles spaces with -0
find . -name "*.log" -print0 | xargs -0 process

# xargs with parallel execution
find . -name "*.log" -print0 | xargs -0 -P 8 -n 1 process
# -P 8: Run 8 processes in parallel
# -n 1: One argument per command invocation
```

**Handling spaces/newlines**:
```bash
# The safe pattern: find -print0 | xargs -0
find /path -type f -name "*.txt" -print0 | xargs -0 grep "pattern"

# With parallelism
find /path -type f -name "*.txt" -print0 | xargs -0 -P 4 -I {} process_file {}

# -I {} replaces the placeholder in the command
find . -name "*.jpg" -print0 | xargs -0 -I {} convert {} -resize 50% {}.small.jpg
```

**xargs -P**: Runs up to N commands simultaneously. Great for CPU-bound parallel tasks.

```bash
# Compress 8 files at once
find . -name "*.txt" -print0 | xargs -0 -P 8 -n 1 gzip
```

---

## B16 — Bash Arrays

**Indexed arrays**:
```bash
# Declare
arr=("one" "two" "three")
declare -a arr2
arr2[0]="a"; arr2[1]="b"

# Append
arr+=("four")

# Access
echo "${arr[0]}"      # one
echo "${arr[@]}"      # all elements
echo "${arr[-1]}"     # three (last element, bash 4.3+)

# Length
echo "${#arr[@]}"     # 4 (number of elements)
echo "${#arr[0]}"     # 3 (length of first element)

# Iterate
for item in "${arr[@]}"; do
    echo "$item"
done

# Iterate with index
for i in "${!arr[@]}"; do
    echo "[$i] = ${arr[$i]}"
done

# Slice
echo "${arr[@]:1:2}"  # two three
```

**Associative arrays**:
```bash
# Declare (must use declare -A)
declare -A config
config[host]="localhost"
config[port]="8080"
config[debug]="true"

# Or initialize
declare -A colors=(
    [red]="#ff0000"
    [green]="#00ff00"
)

# Access
echo "${config[host]}"  # localhost

# Length
echo "${#config[@]}"    # 3

# Iterate keys
for key in "${!config[@]}"; do
    echo "$key = ${config[$key]}"
done

# Iterate values
for value in "${config[@]}"; do
    echo "$value"
done

# Check if key exists
[ -v "config[host]" ] && echo "exists"

# Delete
unset config[debug]
```

**Key differences**: Associative arrays require `declare -A`. Indexed arrays can be created implicitly. Associative arrays use arbitrary string keys; indexed use integers.

---

## B17 — Subshell vs Group Command

**Subshell `(...)`**: Runs in a child process. Variable changes are lost. Has its own exit code.

**Group command `{ ...; }`**: Runs in the current shell. Variable changes persist. Requires semicolons/newlines between commands and after the last command.

```bash
# Subshell — changes lost
x=1
(x=2; echo "Inside: $x")  # Inside: 2
echo "Outside: $x"        # Outside: 1

# Group — changes persist
x=1
{ x=2; echo "Inside: $x"; }  # Inside: 2
echo "Outside: $x"           # Outside: 2
```

**Why piping into while loses variables**:
```bash
count=0
echo "a b c" | while read line; do
    count=$((count + 1))
done
echo "$count"  # 0 — the while ran in a subshell!
```

**Fixes**:
```bash
# Fix 1: Process substitution (bash)
count=0
while read line; do
    count=$((count + 1))
done < <(echo "a b c")
echo "$count"  # 3

# Fix 2: here-string
count=0
while read line; do
    count=$((count + 1))
done <<< "a b c"
echo "$count"  # 3

# Fix 3: lastpipe option (bash 4.2+)
shopt -s lastpipe
count=0
echo "a b c" | while read line; do
    count=$((count + 1))
done
echo "$count"  # 3
```

---

## B18 — Signals and Job Control

**Signal types**:
- **SIGINT (2)**: Ctrl+C. Interactive interrupt. Can be caught.
- **SIGTERM (15)**: Default for `kill`. Graceful termination request. Can be caught.
- **SIGHUP (1)**: Terminal closed/hung up. Often used to reload configs. Can be caught.
- **SIGKILL (9)**: Immediate termination. **Cannot be caught, blocked, or ignored.**

**Graceful shutdown with background processes**:
```bash
#!/bin/bash
set -euo pipefail

declare -a CHILD_PIDS=()

cleanup() {
    echo "Shutting down..."
    # Send SIGTERM to all children
    for pid in "${CHILD_PIDS[@]}"; do
        kill -TERM "$pid" 2>/dev/null || true
    done
    # Wait for graceful exit (with timeout)
    local timeout=10
    for pid in "${CHILD_PIDS[@]}"; do
        (sleep "$timeout"; kill -9 "$pid" 2>/dev/null) &
    done
    wait
    echo "All children stopped."
}

trap cleanup EXIT
trap 'exit 143' TERM
trap 'exit 130' INT

# Start background workers
worker() {
    local id=$1
    while true; do
        echo "Worker $id: working..."
        sleep 5
    done
}

for i in {1..3}; do
    worker "$i" &
    CHILD_PIDS+=($!)
done

echo "Main process running. Press Ctrl+C to stop."
wait  # Wait for all children (blocks until signal)
```

**Job control**: `jobs`, `fg`, `bg`, `Ctrl+Z` (SIGTSTP), `disown`, `nohup`.

---

## B19 — Parallel Log Processing

```bash
#!/bin/bash
set -euo pipefail

INPUT_FILE="large_app.log"
CHUNK_DIR=$(mktemp -d)
RESULT_DIR=$(mktemp -d)
NUM_PARALLEL=8
CHUNK_SIZE=100000
FAILED=0

cleanup() {
    rm -rf "$CHUNK_DIR" "$RESULT_DIR"
}
trap cleanup EXIT

# Processing function
process_chunk() {
    local chunk_file=$1
    local result_file=$2
    local chunk_name
    chunk_name=$(basename "$chunk_file")

    # Simulate processing: extract errors with counts
    if ! grep -E "ERROR|FATAL" "$chunk_file" | \
        awk '{print $4}' | \
        sort | uniq -c | sort -rn > "$result_file"; then
        echo "Failed to process $chunk_name" >&2
        return 1
    fi

    echo "Processed: $chunk_name ($(wc -l < "$result_file") results)"
    return 0
}
export -f process_chunk

# Split the file into chunks
echo "Splitting $INPUT_FILE into chunks of $CHUNK_SIZE lines..."
split -l "$CHUNK_SIZE" -d -a 4 "$INPUT_FILE" "$CHUNK_DIR/chunk_"

# Process chunks in parallel
echo "Processing with $NUM_PARALLEL parallel jobs..."
ls "$CHUNK_DIR"/chunk_* | \
    xargs -P "$NUM_PARALLEL" -I {} bash -c '
        chunk="{}"
        result="'"$RESULT_DIR"'/result_$(basename "$chunk")"
        process_chunk "$chunk" "$result" || exit 1
    ' || FAILED=1

# Check for failures
if [ "$FAILED" -eq 1 ]; then
    echo "ERROR: Some chunks failed to process." >&2
    exit 1
fi

# Merge results
echo "Merging results..."
cat "$RESULT_DIR"/result_* | \
    awk '{sum[$2]+=$1} END {for (k in sum) print sum[k], k}' | \
    sort -rn > final_summary.txt

echo "Done. Results in final_summary.txt"
echo "Total unique error types: $(wc -l < final_summary.txt)"
```

**Performance trade-offs**:
- **Chunk size**: Too small → overhead from process spawning dominates. Too large → less parallelism benefit.
- **Parallelism (-P)**: Match to CPU cores (`nproc`). More than cores causes context-switching overhead.
- **Memory**: Each parallel process uses its own memory. Monitor with large chunks.
- **I/O bound vs CPU bound**: If disk I/O is the bottleneck, more parallelism won't help.

**Error propagation**: `xargs` returns non-zero if any child fails. With `set -e`, the script exits. Alternatively, use `--no-run-if-empty` and check `$?` after xargs.

---

## B20 — exec and File Descriptors

**exec**: Replaces the current shell process with a new program. The shell never returns.

```bash
# Normal command — runs in a child process
ls
echo "This still runs"  # Shell continues

# exec — replaces the shell
exec ls
echo "This NEVER runs"  # Shell was replaced
```

**exec for file descriptor manipulation** (without a command, exec modifies the current shell):
```bash
# Open file descriptor 3 for writing
exec 3>output.txt
echo "To fd 3" >&3
echo "To stdout"  # Normal stdout

# Open for reading
exec 3<input.txt
read -u 3 line  # Read from fd 3

# Duplicate fd
exec 4>&3  # fd 4 now points to same place as fd 3

# Close fd
exec 3>&-  # Close fd 3

# Save and restore stdout
exec 5>&1          # Save stdout to fd 5
exec 1>log.txt     # Redirect stdout to file
echo "Goes to log"
exec 1>&5 5>&-     # Restore stdout, close fd 5
echo "Back to terminal"
```

**Coprocess**:
```bash
# Start a coprocess (runs in background, with bidirectional pipes)
coproc MYPROC {
    while read line; do
        echo "Processed: $line"
    done
}

# Communicate with it
echo "hello" >&"${MYPROC[1]}"
read -u "${MYPROC[0]}" response
echo "$response"  # "Processed: hello"

# Close input
exec {MYPROC[1]}>&-

# Wait for it to finish
wait "$MYPROC_PID"
```

**When to use coprocess**: When you need persistent bidirectional communication with a background process — e.g., a long-running calculation engine, a database connection pool, or an interactive subprocess where you need to send multiple inputs and read multiple outputs over time.

---

# PowerShell (20 Questions)

## PS1 — Write-Output vs Write-Host

**Write-Output**: Sends objects to the pipeline. They can be captured, piped, assigned to variables. This is how functions "return" values.

**Write-Host**: Writes directly to the console/host. Bypasses the pipeline. Cannot be captured. Historically for display only.

```powershell
function Get-Data {
    Write-Output "pipeline data"
    Write-Host "console message"
}

$result = Get-Data
# Console shows: "console message"
# $result contains: "pipeline data"

# Pipeline test:
Get-Data | ForEach-Object { $_.ToUpper() }
# Only "PIPELINE DATA" goes through the pipeline
# "console message" appears but isn't piped
```

**Why it matters**: If you use `Write-Host` in a function, the output cannot be consumed by other commands. It's lost to the pipeline. Use `Write-Output` (or implicit output) for data; use `Write-Host` only for user-facing messages that should never be captured.

**Note**: In PowerShell 5+, `Write-Host` writes to the Information stream (stream 6), so it can be redirected with `6>&1`, but it still shouldn't be used for data.

---

## PS2 — PowerShell Pipeline

The **pipeline** passes objects (not text) between commands. Each command processes items one at a time as they flow through.

**ForEach-Object** (cmdlet): Processes each pipeline object. Has `Begin`, `Process`, `End` blocks. Runs in the pipeline — can be chained. Slower for large collections (per-item overhead).

**foreach statement** (keyword): Language construct. Operates on a collection in memory. Faster. Cannot be directly chained in a pipeline. Must collect all items first.

```powershell
# ForEach-Object — pipeline, streaming
Get-Process | ForEach-Object { $_.CPU } | Measure-Object -Sum

# foreach statement — in-memory collection
$processes = Get-Process
foreach ($p in $processes) {
    $p.CPU
}

# ForEach-Object with begin/end
Get-ChildItem | ForEach-Object -Begin {
    $total = 0
} -Process {
    $total += $_.Length
} -End {
    Write-Output "Total: $total bytes"
}
```

**When to use each**:
- **ForEach-Object**: When streaming from a pipeline, when memory is a concern, when you need to chain further.
- **foreach**: When you have a collection already in memory, when performance matters, when you need `break`/`continue`.

---

## PS3 — PSCustomObject vs Hashtable

**[hashtable]**: Key-value pairs. Keys are unordered (unless `[ordered]`). Not an object with properties — it's a dictionary. No property access via dot notation (well, it works but it's not the intended use).

**[PSCustomObject]**: A proper .NET object with properties. Ordered by default. Supports dot notation naturally. Works better with pipelines, `Select-Object`, `Format-Table`, etc.

```powershell
# Hashtable
$hash = @{ Name = "John"; Age = 30 }
$hash["Name"]  # "John" — indexer
$hash.Name     # "John" — works but it's adapter magic

# PSCustomObject
$obj = [PSCustomObject]@{
    Name = "John"
    Age  = 30
}
$obj.Name     # "John" — true property access
$obj | Format-Table  # Works naturally
$obj | Select-Object Name  # Works naturally
```

**When to use each**:
- **Hashtable**: Internal data storage, passing parameters (splatting), when you need dictionary methods (`.ContainsKey()`, `.Keys`, `.Values`)
- **PSCustomObject**: Outputting structured data, pipeline objects, when properties need to be enumerable/visible to other cmdlets

**Converting**:
```powershell
# Hashtable → PSCustomObject
$hash = @{ Name = "John"; Age = 30 }
$obj = [PSCustomObject]$hash
# Or:
$obj = New-Object PSObject -Property $hash
# Or (preserves order):
$obj = [PSCustomObject]([ordered]$hash)

# PSCustomObject → Hashtable
$obj = [PSCustomObject]@{ Name = "John" }
$hash = @{}
$obj.PSObject.Properties | ForEach-Object { $hash[$_.Name] = $_.Value }
```

---

## PS4 — PowerShell Error Handling

**Terminating errors**: Halt pipeline execution. Thrown by exceptions, `throw`, or cmdlets with `-ErrorAction Stop`. Caught by `try/catch`.

**Non-terminating errors**: Write to error stream but allow continued execution. Most cmdlet errors (file not found, access denied) are non-terminating by default.

**-ErrorAction**: Per-cmdlet parameter that overrides preference. Values: `SilentlyContinue`, `Continue`, `Stop`, `Ignore`, `Inquire`, `Suspend`.

**$ErrorActionPreference**: Global (or scope) preference. Default: `Continue`. Set to `Stop` to make all non-terminating errors terminating.

**try/catch**: Only catches **terminating** errors.

```powershell
# Non-terminating — try/catch won't catch this by default
try {
    Get-Item "C:\nonexistent" -ErrorAction SilentlyContinue
    Write-Host "Continues..."
} catch {
    Write-Host "Never reached"
}

# With -ErrorAction Stop — now it's terminating
try {
    Get-Item "C:\nonexistent" -ErrorAction Stop
} catch {
    Write-Host "Caught: $_"
}

# Global preference
$ErrorActionPreference = 'Stop'
try {
    Get-Item "C:\nonexistent"  # Now terminating
} catch {
    Write-Host "Caught"
}

# finally always runs
try {
    # risky operation
} catch {
    # handle
} finally {
    # cleanup — always executes
}
```

**Interaction**: `-ErrorAction Stop` converts non-terminating to terminating for that cmdlet. `$ErrorActionPreference = 'Stop'` does it globally. `try/catch` only handles terminating errors.

---

## PS5 — Splatting

**Splatting**: Passing a hashtable of parameters to a cmdlet using `@` instead of `$`.

```powershell
# Without splatting
Copy-Item -Path "C:\src" -Destination "D:\dst" -Recurse -Force -Verbose

# With splatting
$params = @{
    Path        = "C:\src"
    Destination = "D:\dst"
    Recurse     = $true
    Force       = $true
    Verbose     = $true
}
Copy-Item @params
```

**Difference from passing a hashtable as a single parameter**:
```powershell
# Splatting — @params expands each key as a named parameter
Copy-Item @params
# Equivalent to: Copy-Item -Path "C:\src" -Destination "D:\dst" ...

# Passing hashtable as single parameter — $params is ONE argument
# This would try to bind the hashtable to the first positional parameter
Copy-Item $params  # ERROR — hashtable isn't a valid Path
```

**Dynamic splatting**:
```powershell
function Copy-WithLog {
    param(
        [string]$Source,
        [string]$Dest,
        [switch]$Force
    )
    
    $copyParams = @{
        Path        = $Source
        Destination = $Dest
        Recurse     = $true
    }
    if ($Force) { $copyParams.Force = $true }
    
    Copy-Item @copyParams
}
```

**Benefits**: Cleaner code, easier parameter management, conditional parameters, reusability.

---

## PS6 — PowerShell Remoting

**Invoke-Command -ComputerName**: Runs a scriptblock on remote machine(s) and returns results. One-to-many execution. Non-interactive.

**Enter-PSSession**: Opens an interactive session on a remote machine. Your prompt changes to reflect the remote context. One-to-one.

```powershell
# One-to-many
Invoke-Command -ComputerName SRV1, SRV2, SRV3 -ScriptBlock {
    Get-Service -Name "W32Time"
}

# Interactive
Enter-PSSession -ComputerName SRV1
# [SRV1]: PS C:\>  — now you're on SRV1
Get-Service W32Time
Exit-PSSession
```

**Protocol**: PowerShell remoting uses **WinRM** (Windows Remote Management), which implements the WS-Management protocol (SOAP over HTTP/HTTPS, default ports 5985/5986).

**SSH**: PowerShell 7+ supports SSH as a transport for remoting (cross-platform):
```powershell
# Requires SSH and PowerShell on both ends
Invoke-Command -HostName linuxserver -ScriptBlock { whoami } -UserName user
Enter-PSSession -HostName linuxserver -UserName user
```

**WinRM vs SSH**:
- WinRM: Windows-native, Kerberos/NTLM auth, requires WinRM service
- SSH: Cross-platform, key-based auth, requires OpenSSH
- Both use the same PowerShell remoting cmdlets

---

## PS7 — Type System and Pipeline Behavior

```powershell
function Get-Items {
    $result = @()
    $result += "one"
    return $result
}
$x = Get-Items
$x.GetType().Name  # "String" — NOT "Object[]"!
```

**Why**: PowerShell unwraps collections when returning from functions. If a function returns a single-element array, PowerShell "unrolls" it to just the single element. `@() + "one"` creates a one-element array, but returning it unwraps to `"one"` (a string).

**When function returns 0 items**:
```powershell
function Get-Empty {
    $result = @()
    return $result
}
$x = Get-Empty
$x.GetType()  # NullReferenceException — $x is $null
```

**The problem**: PowerShell's pipeline unwraps arrays. A 0-element array becomes `$null`. A 1-element array becomes the single element. Only 2+ element arrays stay as arrays.

**Correct pattern**:
```powershell
function Get-Items {
    $result = [System.Collections.Generic.List[string]]::new()
    $result.Add("one")
    # Wrap in comma to prevent unwrapping
    return ,$result.ToArray()
}

# Or use the array subexpression operator
function Get-Items {
    $items = @()
    $items += "one"
    return @($items)  # @() ensures array
}

# Or the recommended approach — output directly
function Get-Items {
    "one"  # Each output goes to pipeline
    "two"
}
$x = @(Get-Items)  # Force array on the receiving end
```

**Key rule**: Use `@()` on the *receiving* side to guarantee an array, or use `return ,` (comma operator) to prevent unwrapping on the *sending* side.

---

## PS8 — Scriptblock vs Function, Double-Hop

**[scriptblock]**: A block of code that can be executed, stored, passed as a parameter, or sent to remote sessions. Not named. Created with `{ }`.

**Function**: A named, reusable block of code registered in the session. Can have parameters, help, etc.

```powershell
# Scriptblock
$block = { Get-Process | Select-Object -First 5 }
& $block  # Execute
$block.Invoke()  # .NET method

# Function
function Get-TopProcesses {
    param([int]$Count = 5)
    Get-Process | Select-Object -First $Count
}
```

**Passing scriptblock to remote session**:
```powershell
$block = { param($path) Get-ChildItem $path | Measure-Object }
Invoke-Command -ComputerName SRV1 -ScriptBlock $block -ArgumentList "C:\"
```

**Double-hop problem**: When you remote from A → B, and B needs to authenticate to C, your credentials don't flow from A → B → C. B has no way to prove it's really you to C.

**Solutions**:
1. **CredSSP**: Delegate credentials from A to B (B can then authenticate to C).
   ```powershell
   # Enable on A (client)
   Enable-WSManCredSSP -Role Client -DelegateComputer SRV1
   # Enable on B (server)
   Enable-WSManCredSSP -Role Server
   # Use it
   Invoke-Command -ComputerName SRV1 -Authentication CredSSP -Credential $cred -ScriptBlock {
       # Now can access network resources as the original user
       Get-Item \\SRV2\share
   }
   ```

2. **-ArgumentList**: Pass explicit credentials or data to avoid needing the hop.
   ```powershell
   Invoke-Command -ComputerName SRV1 -ScriptBlock {
       param($remoteCred)
       # Use explicit credential for the second hop
       Get-Item \\SRV2\share -Credential $remoteCred
   } -ArgumentList (Get-Credential)
   ```

3. **Resource-based Kerberos delegation** (modern, more secure).

---

## PS9 — @() vs [array], Indexing

**@()**: Array subexpression operator. Evaluates the expression inside and guarantees the result is an array. If the expression returns a single item, wraps it in an array. If it returns `$null`, returns an empty array.

**[array]**: Type accelerator for `[System.Array]`. When used as a type constraint, it forces the variable to be an array but doesn't unwrap/rewrap.

```powershell
# @() — guarantees array
$a = @("one")       # Array of 1
$a = @()            # Empty array
$a = @(Get-Process) # Always an array, even if 1 process

# [array] — type constraint
[array]$b = "one"   # Works — converts to array
$b = 42             # Error — can't assign scalar to [array]
```

**Forcing single result into array**:
```powershell
$result = @(Get-Something)  # Always array
$result.Count               # Works even for 0 or 1 items
```

**Indexing $null vs empty array**:
```powershell
$null[0]     # Returns $null (no error!) — this is a known gotcha
@()[0]       # Returns $null (index out of bounds, but no error in PS)
$null.Length # Error: You cannot call a method on a null-valued expression
@().Length   # 0
@().Count    # 0
```

**The $null indexing gotcha**: `$null[0]` returns `$null` without error, which can mask bugs. Always check for `$null` before indexing.

---

## PS10 — Comparison Operators

**Default operators are case-INsensitive**:
- `-eq` / `-ceq`: Equal / Case-sensitive equal
- `-ne` / `-cne`: Not equal
- `-like` / `-clike`: Wildcard match (`*`, `?`, `[]`)
- `-match` / `-cmatch`: Regex match
- `-notmatch` / `-cnotmatch`: Regex non-match
- `-contains` / `-ccontains`: Collection contains value
- `-in` / `-cin`: Value is in collection
- `-notcontains` / `-cnotcontains`
- `-notin` / `-cnotin`

```powershell
"Hello" -eq "hello"    # True (case-insensitive)
"Hello" -ceq "hello"   # False (case-sensitive)

"file.txt" -like "*.txt"     # True
"file.txt" -clike "*.TXT"   # False

"abc123" -match '\d+'        # True
"abc123" -cmatch 'ABC'       # False

# -contains: checks if LEFT (collection) contains RIGHT (value)
$array = 1..10
$array -contains 5     # True
$array -contains 15    # False

# -in: checks if LEFT (value) is in RIGHT (collection)
5 -in $array           # True
15 -in $array          # False

# They're mirror images:
$array -contains 5  ≡  5 -in $array
```

**Key difference -contains vs -in**: `-contains` has the collection on the left; `-in` has the value on the left. They test the same thing but read differently.

---

## PS11 — PowerShell Modules

**Script module (.psm1)**: A PowerShell file containing functions, variables, etc. Loaded with `Import-Module`.

**Manifest module (.psd1)**: A manifest file that describes a module — its version, author, required dependencies, exported functions, etc. Points to a script module or binary module.

**Binary module**: A compiled .NET assembly (.dll) containing cmdlets written in C# or other .NET languages.

```powershell
# Script module (MyModule.psm1)
function Get-Something {
    param([string]$Name)
    "Hello, $Name"
}
Export-ModuleMember -Function Get-Something

# Manifest (MyModule.psd1)
@{
    ModuleVersion = '1.0.0'
    Author = 'John Doe'
    RootModule = 'MyModule.psm1'
    FunctionsToExport = @('Get-Something')
    PowerShellVersion = '7.0'
}
New-ModuleManifest -Path MyModule.psd1 -RootModule MyModule.psm1
```

**Import-Module**:
```powershell
# Import by name (searches PSModulePath)
Import-Module MyModule

# Import by path
Import-Module .\MyModule.psm1

# Import with specific version
Import-Module MyModule -RequiredVersion 2.0

# Force reimport
Import-Module MyModule -Force
```

**Module auto-loading**: PowerShell automatically imports modules when you call one of their exported functions (if the module is in `$env:PSModulePath`).

---

## PS12 — String Interpolation

**Double quotes (`"..."`)**: Variables and subexpressions are interpolated.
**Single quotes (`'...'`)**: Everything is literal.

```powershell
$name = "World"
$count = 42

"Hello, $name"           # Hello, World
'Hello, $name'           # Hello, $name (literal)

"Count: $count"          # Count: 42
"Count: $($count + 1)"  # Count: 43 (subexpression)
"Date: $(Get-Date)"      # Date: 01/15/2024... (command)
```

**Including expressions**:
```powershell
# Simple variable
"Value: $myVar"

# Property access — needs $()
"Name: $($obj.Name)"

# Method calls
"Upper: $('hello'.ToUpper())"

# Array element
"First: $($array[0])"

# Escaping special characters
"Cost: `$100"            # Cost: $100 (escaped dollar sign)
"Tab:`there"             # Tab:	here
"Newline:`nSecond line"  # Literal newline
```

**Here-string (`@"..."@`)**: Multi-line string with interpolation. The closing `"@` must be at the start of a line.

```powershell
$json = @"
{
    "name": "$name",
    "count": $count,
    "timestamp": "$(Get-Date -Format 'yyyy-MM-dd')"
}
"@

# Literal here-string (no interpolation)
$literal = @'
{
    "name": "$name"  — literal $name
}
'@
```

---

## PS13 — Get-Member and Object Exploration

**Get-Member**: Reveals the type, properties, and methods of objects in the pipeline.

```powershell
Get-Process | Get-Member
Get-ChildItem | Get-Member -MemberType Property
"hello" | Get-Member
```

**Properties**: Data stored on the object (e.g., `Name`, `Length`, `CPU`). Readable (and sometimes writable) values.

**Methods**: Actions the object can perform (e.g., `.ToUpper()`, `.Trim()`, `.StartsWith()`).

**NoteProperties**: Properties added dynamically by PowerShell (often by `Add-Member` or `Select-Object`). Not part of the original .NET class.

```powershell
# Adding a NoteProperty
$obj = [PSCustomObject]@{ Name = "test" }
$obj | Add-Member -MemberType NoteProperty -Name "Custom" -Value 42
$obj | Get-Member
# Shows: Name (NoteProperty), Custom (NoteProperty)
```

**Select-Object vs Where-Object**:
- **Select-Object**: Projects/transforms — selects specific properties, creates calculated properties, limits results (`-First`, `-Last`, `-Skip`).
- **Where-Object**: Filters — returns objects that match a condition.

```powershell
# Select-Object — choose what to show
Get-Process | Select-Object Name, CPU, @{N='Megabytes';E={$_.WorkingSet64 / 1MB}}

# Where-Object — filter what passes through
Get-Process | Where-Object { $_.CPU -gt 100 }

# Combined
Get-Process | Where-Object { $_.CPU -gt 100 } | Select-Object Name, CPU
```

---

## PS14 — PowerShell Classes

**PowerShell classes (v5+)**: Define custom types with properties, methods, constructors, and inheritance.

```powershell
class Server {
    # Properties with types
    [string]$Name
    [string]$IPAddress
    [int]$Port = 8080  # Default value
    [bool]$IsOnline

    # Static property
    static [int]$TotalServers = 0

    # Constructor
    Server([string]$name, [string]$ip) {
        $this.Name = $name
        $this.IPAddress = $ip
        [Server]::TotalServers++
    }

    # Default constructor
    Server() {
        [Server]::TotalServers++
    }

    # Method
    [string]ToString() {
        return "$($this.Name) ($($this.IPAddress):$($this.Port))"
    }

    # Static method
    static [void]ResetCount() {
        [Server]::TotalServers = 0
    }
}

# Usage
$srv = [Server]::new("web01", "10.0.0.1")
$srv.Port = 443
$srv.ToString()  # "web01 (10.0.0.1:443)"
```

**Differences from C# classes**:
- No interfaces (only inheritance)
- No access modifiers (public/private) on members — everything is public
- No generics
- Limited method overloading
- No partial classes
- Can't define events directly
- Must be defined before use (top of script)

**Limitations**:
- Single inheritance only
- No interfaces
- No property getters/setters with logic (just simple properties)
- Can't use `using` namespaces inline easily
- Classes are loaded when the script is parsed, not at runtime

**When to use class vs function**:
- **Class**: When you need structured data with behavior, when you want type safety, when modeling domain objects, when you need inheritance
- **Function**: For operations/actions, pipeline integration, when you don't need state, for cmdlet-like behavior

---

## PS15 — CmdletBinding and Advanced Functions

**[CmdletBinding()]**: Transforms a simple function into an "advanced function" with cmdlet-like features.

```powershell
function Get-TopProcess {
    [CmdletBinding(SupportsShouldProcess, DefaultParameterSetName='ByName')]
    param(
        [Parameter(Mandatory, ValueFromPipeline)]
        [string]$Name,

        [Parameter(ParameterSetName='ById')]
        [int]$Id
    )
    
    begin {
        # Runs once, before pipeline items
        Write-Verbose "Starting..."
    }
    
    process {
        # Runs once per pipeline item
        if ($PSCmdlet.ShouldProcess($Name, "Get process")) {
            Get-Process -Name $Name -ErrorAction SilentlyContinue
        }
    }
    
    end {
        # Runs once, after all pipeline items
        Write-Verbose "Done."
    }
}
```

**What [CmdletBinding()] enables**:
- Common parameters: `-Verbose`, `-Debug`, `-ErrorAction`, `-WarningAction`, `-WhatIf`, `-Confirm`
- `SupportsShouldProcess`: Enables `-WhatIf` and `-Confirm`
- `DefaultParameterSetName`: Which parameter set to use if ambiguous
- `ValueFromPipeline`: Automatically binds pipeline input to parameter
- Parameter validation attributes: `[ValidateSet()]`, `[ValidateRange()]`, `[ValidateNotNull()]`
- `$PSCmdlet` variable access

**Begin/Process/End blocks**:
- **Begin**: Initialization. Runs once. Good for setup, connections, counters.
- **Process**: Main logic. Runs once per pipeline object. `$_` or the bound parameter contains the current item.
- **End**: Cleanup. Runs once. Good for outputting summaries, closing connections.

If no blocks are specified, the entire function body is treated as `process` (for advanced functions) or runs once (for simple functions).

---

## PS16 — PowerShell Providers

**Providers** expose different data stores as "drives" that can be navigated like a file system.

**Built-in providers**:
- **FileSystem**: `C:\`, `D:\`
- **Registry**: `HKLM:\`, `HKCU:\`
- **Certificate**: `Cert:\`
- **Environment**: `Env:\`
- **Variable**: `Variable:\`
- **Function**: `Function:\`
- **WSMan**: `WSMan:\`
- **Alias**: `Alias:\`

```powershell
# List all providers
Get-PSProvider

# List all drives
Get-PSDrive

# Access registry like a file system
Set-Location HKLM:\SOFTWARE\Microsoft
Get-ChildItem  # Lists registry keys like directories
Get-ItemProperty -Path ".\Windows\CurrentVersion"  # Lists registry values

# Create a new PSDrive
New-PSDrive -Name "HKCR" -PSProvider Registry -Root HKEY_CLASSES_ROOT
Set-Location HKCR:
Get-ChildItem

# Certificates
Get-ChildItem Cert:\LocalMachine\My
Get-ChildItem Cert:\CurrentUser\Root | Where-Object { $_.NotAfter -lt (Get-Date) }

# Environment variables
Get-ChildItem Env:
Get-Item Env:PATH
$env:PATH = "new value"  # Direct access

# Get-ChildItem works across providers
Get-ChildItem C:\          # Files
Get-ChildItem HKLM:\SOFTWARE  # Registry keys
Get-ChildItem Cert:\LocalMachine\My  # Certificates
Get-ChildItem Env:         # Environment variables
```

**Why this matters**: The same cmdlets (`Get-ChildItem`, `Get-Item`, `Set-Location`, `Copy-Item`, etc.) work across all providers. You learn one set of commands and can navigate any hierarchical data store.

---

## PS17 — Runspaces and Thread Safety

**[runspace]**: The operational environment where PowerShell code executes. Each PowerShell session (console, ISE) has a default runspace. A runspace is single-threaded.

**[runspacepool]**: A collection of runspaces that can execute multiple PowerShell operations concurrently. More efficient than creating individual runspaces.

**[powershell]** object: Represents a PowerShell pipeline that can be invoked synchronously or asynchronously within a runspace.

```powershell
# Manual runspace management
$pool = [runspacefactory]::CreateRunspacePool(1, 5)
$pool.Open()

$jobs = @()
1..5 | ForEach-Object {
    $ps = [powershell]::Create()
    $ps.RunspacePool = $pool
    $ps.AddScript({
        param($n)
        Start-Sleep -Seconds 2
        "Task $n completed at $(Get-Date -Format 'HH:mm:ss')"
    }).AddArgument($_)
    
    $handle = $ps.BeginInvoke()
    $jobs += @{ PS = $ps; Handle = $handle }
}

# Collect results
foreach ($job in $jobs) {
    $result = $job.PS.EndInvoke($job.Handle)
    $result
    $job.PS.Dispose()
}
$pool.Close()
```

**ForEach-Object -Parallel (PowerShell 7+)**:
```powershell
# Much simpler for most use cases
1..100 | ForEach-Object -Parallel {
    # $_ is the current item
    Start-Sleep -Milliseconds (Get-Random -Maximum 500)
    "Processed: $_"
} -ThrottleLimit 10
```

**Key differences**:
- **ForEach-Object -Parallel**: Easy to use, creates new runspace per item (or reuses from pool), limited to scriptblocks, variables need `$using:` scope.
- **Manual runspace management**: More control, can share state via shared runspace, better for long-running services, more complex.

**Thread safety**: Each runspace is single-threaded. Shared variables between runspaces are NOT thread-safe. Use `ForEach-Object -Parallel`'s `$using:` for read-only access, or use thread-safe collections (`[System.Collections.Concurrent.ConcurrentDictionary]`).

---

## PS18 — PSScriptAnalyzer

**PSScriptAnalyzer**: A static code analyzer for PowerShell. Checks scripts against best practices, style guidelines, and common pitfalls.

**Rules**: Individual checks (e.g., `PSAvoidUsingWriteHost`, `PSUseApprovedVerbs`, `PSAvoidUsingPlainTextForPassword`). Each rule has a diagnostic.

**Severity levels**:
- **Error**: Critical issues that will likely cause bugs
- **Warning**: Potential issues, code smells
- **Information**: Style suggestions, best practice recommendations

```powershell
# Install
Install-Module PSScriptAnalyzer

# Run analysis
Invoke-ScriptAnalyzer -Path .\MyScript.ps1

# With specific rules
Invoke-ScriptAnalyzer -Path .\MyScript.ps1 -IncludeRule @('PSAvoidUsingWriteHost', 'PSUseShouldProcessForStateChangingFunctions')

# Exclude rules
Invoke-ScriptAnalyzer -Path .\MyScript.ps1 -ExcludeRule 'PSAvoidUsingWriteHost'

# Custom severity threshold
Invoke-ScriptAnalyzer -Path .\MyScript.ps1 -Severity Warning
```

**Suppressing rules**:
```powershell
# Inline suppression
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingWriteHost', '')]
param()

# Or per-function
function Write-Banner {
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingWriteHost', '')]
    param([string]$Message)
    Write-Host $Message  # Intentional use
}
```

**Custom rules**: Create a module with functions named `Measure-*` that return diagnostic records.

**CI/CD integration**:
```yaml
# GitHub Actions example
- name: Run PSScriptAnalyzer
  run: |
    Install-Module PSScriptAnalyzer -Force
    $results = Invoke-ScriptAnalyzer -Path ./src -Recurse -Severity Warning
    if ($results) {
      $results | Format-Table
      exit 1  # Fail the build
    }
```

**Configuration file** (`PSScriptAnalyzerSettings.psd1`):
```powershell
@{
    Rules = @{
        PSAvoidUsingWriteHost = @{ Enable = $false }
        PSUseApprovedVerbs = @{ Enable = $true }
    }
    ExcludeRules = @('PSAvoidUsingPlainTextForPassword')
}
```

---

## PS19 — $using: scope, ArgumentList, Serialization Limits

**$using: scope**: Passes local variables to remote sessions, background jobs, or parallel execution contexts. The variable is serialized and deserialized.

```powershell
# Remote session
$path = "C:\logs"
Invoke-Command -ComputerName SRV1 -ScriptBlock {
    Get-ChildItem $using:path  # $using:path brings local $path
}

# ForEach-Object -Parallel
$threshold = 100
Get-Process | ForEach-Object -Parallel {
    if ($_.CPU -gt $using:threshold) {
        $_.Name
    }
}

# Background job
$config = @{ Server = "db01" }
Start-Job -ScriptBlock {
    Connect-Server $using:config.Server
}
```

**-ArgumentList**: Passes values as parameters to the scriptblock. More explicit, allows multiple values.

```powershell
Invoke-Command -ComputerName SRV1 -ScriptBlock {
    param($path, $filter)
    Get-ChildItem $path -Filter $filter
} -ArgumentList "C:\logs", "*.txt"
```

**When to use each**:
- **$using:**: Quick, convenient, for simple values. Read-only in the remote context.
- **-ArgumentList**: More explicit, better for complex objects, works with param() blocks, more testable.

**Serialization limits (CLIXML)**:
- Objects are serialized/deserialized when crossing remoting boundaries
- **Depth limit**: Default serialization depth is 2. Objects nested deeper lose data.
- **Deserialized objects**: Have properties but NOT methods. They're "clones" — changes don't propagate back.
- **Live objects** (like open connections, file handles) cannot be serialized.

```powershell
# Deep object gets truncated
$deep = @{ Level1 = @{ Level2 = @{ Level3 = @{ Level4 = "data" } } } }
Invoke-Command -ComputerName SRV1 -ScriptBlock {
    $using:deep.Level1.Level2.Level3  # May be empty due to depth limit
}

# Increase depth
Invoke-Command -ComputerName SRV1 -ScriptBlock { ... } -Depth 5

# Methods don't survive serialization
$result = Invoke-Command -ComputerName SRV1 -ScriptBlock { Get-Process -Name "notepad" }
$result.GetType()  # Deserialized.System.Diagnostics.Process
$result.Kill()    # ERROR — no methods on deserialized object
```

**Solutions for complex objects**: Use `-ArgumentList` with JSON strings, use `Export-Clixml`/`Import-Clixml` explicitly, or re-create objects on the remote side.

---

## PS20 — Desired State Configuration (DSC)

**DSC**: A declarative configuration management platform built into PowerShell. You describe the desired state of a system, and DSC ensures it matches.

**Configurations**: PowerShell syntax that compiles into MOF (Managed Object Format) files describing desired state.

**Resources**: Building blocks that manage specific aspects (File, Registry, Service, Package, WindowsFeature, Script, etc.).

**Local Configuration Manager (LCM)**: The engine on each node that applies configurations, monitors drift, and reports status.

```powershell
# Configuration
Configuration WebServerSetup {
    param(
        [string[]]$NodeName = 'localhost'
    )
    
    Import-DscResource -ModuleName PSDesiredStateConfiguration
    Import-DscResource -ModuleName xWebAdministration
    
    Node $NodeName {
        WindowsFeature IIS {
            Ensure = 'Present'
            Name   = 'Web-Server'
        }
        
        File WebsiteContent {
            Ensure = 'Present'
            SourcePath = '\\server\share\site'
            DestinationPath = 'C:\inetpub\wwwroot'
            Type = 'Directory'
            Recurse = $true
            DependsOn = '[WindowsFeature]IIS'
        }
        
        Service W3SVC {
            Name = 'W3SVC'
            State = 'Running'
            StartupType = 'Automatic'
        }
    }
}

# Compile to MOF
WebServerSetup -NodeName "web01" -OutputPath "C:\DSC"

# Apply
Start-DscConfiguration -Path "C:\DSC" -Wait -Verbose

# Check compliance
Test-DscConfiguration
Get-DscConfiguration
```

**Windows PowerShell vs PowerShell 7+ DSC**:
- **Windows PowerShell 5.1**: DSC 1.0/2.0, built-in, uses MOF files, LCM v1/v2
- **PowerShell 7+**: DSC 3.0 (in development), uses a new resource model, JSON-based, cross-platform

**What replaced DSC in modern IaC**:
- **Ansible**: Agentless, YAML-based, cross-platform
- **Chef/Puppet**: Agent-based, Ruby DSL, mature ecosystem
- **Terraform**: Cloud infrastructure provisioning
- **Azure Automation State Configuration**: DSC in the cloud
- **Guest Configuration (Azure Policy)**: Microsoft's modern replacement for DSC compliance

DSC is still supported but Microsoft has shifted focus to Azure Policy Guest Configuration and third-party tools for configuration management. DSC 3.0 aims to be a lightweight, cross-platform configuration engine.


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

You are Judge A. Score ONLY chunk 6 (chunk6-js-bash-powershell), run 1, model_dir hetzner-glm-5.3. The reference file may cover more than this chunk; use only the parts for these questions. Score exactly these 60 question IDs, no others: JS1, JS2, JS3, JS4, JS5, JS6, JS7, JS8, JS9, JS10, JS11, JS12, JS13, JS14, JS15, JS16, JS17, JS18, JS19, JS20, B1, B2, B3, B4, B5, B6, B7, B8, B9, B10, B11, B12, B13, B14, B15, B16, B17, B18, B19, B20, PS1, PS2, PS3, PS4, PS5, PS6, PS7, PS8, PS9, PS10, PS11, PS12, PS13, PS14, PS15, PS16, PS17, PS18, PS19, PS20. Use chunk key "6" in the output JSON.