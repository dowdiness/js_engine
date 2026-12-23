///|
test "issue 423 with-statement compound assignment PutValue targets scope object" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  let source =
    #|function testFunction() {
    #|  var x = 0;
    #|  var scope = { get x() { delete this.x; return 2; } };
    #|  with (scope) { x *= 3; }
    #|  if (scope.x !== 6) throw new Error('scope.x === ' + scope.x);
    #|  if (x !== 0) throw new Error('outer x === ' + x);
    #|}
    #|testFunction();
  let _ = realm.eval(source)
}

///|
test "issue 423 with-statement all compound assignment operators with self-deleting getter" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  let source =
    #|function checkDirect(label, op, rhs, expected) {
    #|  var x = 100;
    #|  var scope = { get x() { delete this.x; return 8; } };
    #|  var res;
    #|  with (scope) {
    #|    res = eval('x ' + op + ' ' + rhs);
    #|  }
    #|  if (res !== expected) throw new Error(label + ' res: ' + res);
    #|  if (scope.x !== expected) throw new Error(label + ' scope.x: ' + scope.x);
    #|  if (x !== 100) throw new Error(label + ' outer x: ' + x);
    #|}
    #|checkDirect('*=', '*=', 3, 24);
    #|checkDirect('/=', '/=', 2, 4);
    #|checkDirect('%=', '%=', 5, 3);
    #|checkDirect('+=', '+=', 4, 12);
    #|checkDirect('-=', '-=', 3, 5);
    #|checkDirect('<<=', '<<=', 1, 16);
    #|checkDirect('>>=', '>>=', 1, 4);
    #|checkDirect('>>>=', '>>>=', 1, 4);
    #|checkDirect('&=', '&=', 12, 8);
    #|checkDirect('^=', '^=', 3, 11);
    #|checkDirect('|=', '|=', 3, 11);
    #|checkDirect('**=', '**=', 2, 64);
    #|
    #|// Direct (non-eval) compound assignments and closures inside with
    #|(function() {
    #|  var x = 0;
    #|  var s1 = { get x() { delete this.x; return 10; } };
    #|  with (s1) { x += 5; }
    #|  if (s1.x !== 15 || x !== 0) throw new Error('direct += failed');
    #|
    #|  var s2 = { x: 10 };
    #|  with (s2) { x -= (delete s2.x, 3); }
    #|  if (s2.x !== 7 || x !== 0) throw new Error('direct -= delete in rhs failed');
    #|
    #|  var s3 = { get x() { delete this.x; return 2; } };
    #|  var f;
    #|  with (s3) { f = function() { return x *= 3; }; }
    #|  var r3 = f();
    #|  if (r3 !== 6 || s3.x !== 6 || x !== 0) throw new Error('closure *= failed');
    #|})();
  let _ = realm.eval(source)
}

///|
test "issue 423 with-statement logical compound assignment PutValue targets scope object" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  let source =
    #|(function() {
    #|  var x = 99;
    #|  var s1 = { get x() { delete this.x; return 2; } };
    #|  with (s1) { var r1 = (x &&= 7); }
    #|  if (r1 !== 7 || s1.x !== 7 || x !== 99) throw new Error('&&= assign failed');
    #|
    #|  var s2 = { get x() { delete this.x; return 0; } };
    #|  with (s2) { var r2 = (x &&= 7); }
    #|  if (r2 !== 0 || ('x' in s2) || x !== 99) throw new Error('&&= short-circuit failed');
    #|
    #|  var s3 = { get x() { delete this.x; return 0; } };
    #|  with (s3) { var r3 = (x ||= 11); }
    #|  if (r3 !== 11 || s3.x !== 11 || x !== 99) throw new Error('||= assign failed');
    #|
    #|  var s4 = { get x() { delete this.x; return null; } };
    #|  with (s4) { var r4 = (x ??= 13); }
    #|  if (r4 !== 13 || s4.x !== 13 || x !== 99) throw new Error('??= assign failed');
    #|})();
  let _ = realm.eval(source)
}

///|
test "issue 423 with-statement prefix and postfix update PutValue targets scope object" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  let source =
    #|(function() {
    #|  var x = 0;
    #|  var s1 = { get x() { delete this.x; return 2; } };
    #|  with (s1) { var r1 = ++x; }
    #|  if (r1 !== 3 || s1.x !== 3 || x !== 0) throw new Error('++x failed');
    #|
    #|  var s2 = { get x() { delete this.x; return 2; } };
    #|  with (s2) { var r2 = --x; }
    #|  if (r2 !== 1 || s2.x !== 1 || x !== 0) throw new Error('--x failed');
    #|
    #|  var s3 = { get x() { delete this.x; return 2; } };
    #|  with (s3) { var r3 = x++; }
    #|  if (r3 !== 2 || s3.x !== 3 || x !== 0) throw new Error('x++ failed');
    #|
    #|  var s4 = { get x() { delete this.x; return 2; } };
    #|  with (s4) { var r4 = x--; }
    #|  if (r4 !== 2 || s4.x !== 1 || x !== 0) throw new Error('x-- failed');
    #|
    #|  var s5 = { x: { valueOf: function() { delete s5.x; return 5; } } };
    #|  with (s5) { var r5 = ++x; }
    #|  if (r5 !== 6 || s5.x !== 6 || x !== 0) throw new Error('valueOf delete ++x failed');
    #|})();
  let _ = realm.eval(source)
}

///|
test "issue 423 with-statement strict mode and non-writable PutValue semantics" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  let source =
    #|function assertThrows(label, ctor, fn) {
    #|  var threw = false;
    #|  try { fn(); } catch (e) {
    #|    threw = true;
    #|    if (!(e instanceof ctor)) throw new Error(label + ' wrong error: ' + e);
    #|  }
    #|  if (!threw) throw new Error(label + ' did not throw');
    #|}
    #|
    #|// Strict closure: self-deleting getter throws ReferenceError on PutValue
    #|(function() {
    #|  var x = 0;
    #|  var scope = { get x() { delete this.x; return 2; } };
    #|  var f;
    #|  with (scope) { f = function() { 'use strict'; x *= 3; }; }
    #|  assertThrows('strict compound deleted', ReferenceError, f);
    #|  if (x !== 0 || ('x' in scope)) throw new Error('strict compound mutated state');
    #|})();
    #|
    #|// Strict closure: logical assign with self-deleting getter throws ReferenceError
    #|(function() {
    #|  var x = 0;
    #|  var scope = { get x() { delete this.x; return 2; } };
    #|  var f;
    #|  with (scope) { f = function() { 'use strict'; x &&= 3; }; }
    #|  assertThrows('strict logical deleted', ReferenceError, f);
    #|  if (x !== 0 || ('x' in scope)) throw new Error('strict logical mutated state');
    #|})();
    #|
    #|// Strict closure: prefix/postfix update with self-deleting getter throws ReferenceError
    #|(function() {
    #|  var x = 0;
    #|  var scope = { get x() { delete this.x; return 2; } };
    #|  var f;
    #|  with (scope) { f = function() { 'use strict'; ++x; }; }
    #|  assertThrows('strict ++x deleted', ReferenceError, f);
    #|  if (x !== 0 || ('x' in scope)) throw new Error('strict ++x mutated state');
    #|})();
    #|
    #|// Non-writable property: sloppy ignores write, strict throws TypeError
    #|(function() {
    #|  var x = 0;
    #|  var scope = {};
    #|  Object.defineProperty(scope, 'x', { value: 2, writable: false, configurable: true });
    #|  with (scope) { var r = (x *= 3); }
    #|  if (r !== 6 || scope.x !== 2 || x !== 0) throw new Error('sloppy non-writable failed');
    #|
    #|  var f;
    #|  with (scope) { f = function() { 'use strict'; x *= 3; }; }
    #|  assertThrows('strict non-writable', TypeError, f);
    #|  if (scope.x !== 2 || x !== 0) throw new Error('strict non-writable mutated');
    #|})();
    #|
    #|// Getter-only property: sloppy ignores write, strict throws TypeError
    #|(function() {
    #|  var x = 0;
    #|  var scope = { get x() { return 2; } };
    #|  with (scope) { var r = (x *= 3); }
    #|  if (r !== 6 || scope.x !== 2 || x !== 0) throw new Error('sloppy getter-only failed');
    #|
    #|  var f;
    #|  with (scope) { f = function() { 'use strict'; x *= 3; }; }
    #|  assertThrows('strict getter-only', TypeError, f);
    #|})();
  let _ = realm.eval(source)
}

///|
test "issue 423 with-statement unscopables outer fallback and shadowed immutable globals" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  let source =
    #|// Symbol.unscopables blocks scope binding -> falls back to outer
    #|(function() {
    #|  var x = 10;
    #|  var scope = { x: 2, [Symbol.unscopables]: { x: true } };
    #|  with (scope) { x *= 3; }
    #|  if (x !== 30 || scope.x !== 2) throw new Error('unscopables *= failed');
    #|
    #|  with (scope) { ++x; }
    #|  if (x !== 31 || scope.x !== 2) throw new Error('unscopables ++x failed');
    #|
    #|  with (scope) { x &&= 5; }
    #|  if (x !== 5 || scope.x !== 2) throw new Error('unscopables &&= failed');
    #|})();
    #|
    #|// Property absent on scope initially -> falls back to outer even if RHS adds it to scope
    #|(function() {
    #|  var x = 10;
    #|  var scope = {};
    #|  with (scope) { x += (scope.x = 999, 5); }
    #|  if (x !== 15 || scope.x !== 999) throw new Error('absent on scope *= failed');
    #|})();
    #|
    #|// Prototype property deleted during getter -> PutValue creates own property on scope
    #|(function() {
    #|  var x = 0;
    #|  var proto = { get x() { delete proto.x; return 4; } };
    #|  var scope = Object.create(proto);
    #|  with (scope) { x *= 3; }
    #|  if (scope.x !== 12 || !Object.prototype.hasOwnProperty.call(scope, 'x') || ('x' in proto) || x !== 0) {
    #|    throw new Error('prototype delete failed');
    #|  }
    #|})();
    #|
    #|// Shadowing immutable global (undefined) on with object
    #|(function() {
    #|  var scope = { undefined: 2 };
    #|  with (scope) { undefined *= 3; }
    #|  if (scope.undefined !== 6) throw new Error('shadowed undefined *= failed');
    #|})();
    #|
    #|// Simple assignment deleting property in RHS
    #|(function() {
    #|  var x = 0;
    #|  var scope = { x: 1 };
    #|  with (scope) { x = (delete scope.x, 42); }
    #|  if (scope.x !== 42 || x !== 0) throw new Error('simple assign delete in rhs failed');
    #|})();
    #|
    #|// Proxy as with object: retains selected base through GetValue and PutValue
    #|(function() {
    #|  var x = 0;
    #|  var target = { get x() { delete target.x; return 3; } };
    #|  var log = [];
    #|  var proxy = new Proxy(target, {
    #|    has: function(t, k) { log.push('has:' + String(k)); return k in t; },
    #|    get: function(t, k, r) {
    #|      log.push('get:' + (typeof k === 'symbol' ? 'unscopables' : String(k)));
    #|      return Reflect.get(t, k, r);
    #|    },
    #|    set: function(t, k, v, r) {
    #|      log.push('set:' + String(k) + '=' + v);
    #|      return Reflect.set(t, k, v, r);
    #|    }
    #|  });
    #|  with (proxy) { x *= 4; }
    #|  if (target.x !== 12 || x !== 0) throw new Error('proxy *= target.x=' + target.x + ' x=' + x);
    #|  var expected = 'has:x,get:unscopables,has:x,get:x,has:x,set:x=12';
    #|  if (log.join(',') !== expected) throw new Error('proxy log: ' + log.join(','));
    #|})();
  let _ = realm.eval(source)
}

///|
test "issue 423 with-statement destructuring assignment PutValue targets scope object" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  let source =
    #|function assertThrows(label, ctor, fn) {
    #|  var threw = false;
    #|  try { fn(); } catch (e) {
    #|    threw = true;
    #|    if (!(e instanceof ctor)) throw new Error(label + ' wrong error: ' + e);
    #|  }
    #|  if (!threw) throw new Error(label + ' did not throw');
    #|}
    #|
    #|// Array destructuring: iterator next() deletes scope.x after lref resolved
    #|(function() {
    #|  var x = 0;
    #|  var scope = { x: 1 };
    #|  var iter = {
    #|    [Symbol.iterator]: function() {
    #|      return {
    #|        next: function() {
    #|          delete scope.x;
    #|          return { value: 42, done: false };
    #|        }
    #|      };
    #|    }
    #|  };
    #|  with (scope) { [x] = iter; }
    #|  if (scope.x !== 42 || x !== 0) throw new Error('array destructure [x] failed');
    #|})();
    #|
    #|// Array rest destructuring: iterator next() deletes scope.x after lref resolved
    #|(function() {
    #|  var x = 0;
    #|  var scope = { x: 1 };
    #|  var iter = {
    #|    [Symbol.iterator]: function() {
    #|      var i = 0;
    #|      return {
    #|        next: function() {
    #|          if (i++ === 0) {
    #|            delete scope.x;
    #|            return { value: 7, done: false };
    #|          }
    #|          return { done: true };
    #|        }
    #|      };
    #|    }
    #|  };
    #|  with (scope) { [...x] = iter; }
    #|  if (!Array.isArray(scope.x) || scope.x[0] !== 7 || x !== 0) {
    #|    throw new Error('array destructure [...x] failed');
    #|  }
    #|})();
    #|
    #|// Object destructuring: source getter deletes scope.x after lref resolved
    #|(function() {
    #|  var x = 0;
    #|  var scope = { x: 1 };
    #|  with (scope) {
    #|    ({ a: x } = { get a() { delete scope.x; return 42; } });
    #|  }
    #|  if (scope.x !== 42 || x !== 0) throw new Error('object destructure {a: x} failed');
    #|})();
    #|
    #|// Object destructuring with default value deleting scope.x
    #|(function() {
    #|  var x = 0;
    #|  var scope = { x: 1 };
    #|  with (scope) {
    #|    ({ x = (delete scope.x, 42) } = {});
    #|  }
    #|  if (scope.x !== 42 || x !== 0) throw new Error('object destructure default failed');
    #|})();
    #|
    #|// Object rest destructuring: source getter deletes scope.x after lref resolved
    #|(function() {
    #|  var x = 0;
    #|  var scope = { x: 1 };
    #|  with (scope) {
    #|    ({ ...x } = { get a() { delete scope.x; return 99; } });
    #|  }
    #|  if (!scope.x || scope.x.a !== 99 || x !== 0) throw new Error('object rest destructure failed');
    #|})();
    #|
    #|// Strict closure destructuring: deleted scope.x throws ReferenceError
    #|(function() {
    #|  var x = 0;
    #|  var scope = { x: 1 };
    #|  var f;
    #|  with (scope) {
    #|    f = function() {
    #|      'use strict';
    #|      ({ a: x } = { get a() { delete scope.x; return 42; } });
    #|    };
    #|  }
    #|  assertThrows('strict destructure deleted', ReferenceError, f);
    #|  if (x !== 0 || ('x' in scope)) throw new Error('strict destructure mutated');
    #|})();
  let _ = realm.eval(source)
}

///|
test "issue 423 with-statement proxy traps and strict function edge cases" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  let source =
    #|function assertThrows(label, ctor, fn) {
    #|  var threw = false;
    #|  try { fn(); } catch (e) {
    #|    threw = true;
    #|    if (!(e instanceof ctor)) throw new Error(label + ' wrong error: ' + e);
    #|  }
    #|  if (!threw) throw new Error(label + ' did not throw');
    #|}
    #|
    #|function makeTrackedProxy(target, log, setResult) {
    #|  return new Proxy(target, {
    #|    has: function(t, k) {
    #|      log.push('has:' + String(k));
    #|      return Reflect.has(t, k);
    #|    },
    #|    get: function(t, k, r) {
    #|      log.push('get:' + (typeof k === 'symbol' ? 'unscopables' : String(k)));
    #|      return Reflect.get(t, k, r);
    #|    },
    #|    set: function(t, k, v, r) {
    #|      log.push('set:' + String(k) + '=' + v);
    #|      if (setResult === false) return false;
    #|      return Reflect.set(t, k, v, r);
    #|    }
    #|  });
    #|}
    #|
    #|// Proxy with simple assignment where RHS deletes target.x
    #|(function() {
    #|  var x = 0;
    #|  var target = { x: 1 };
    #|  var log = [];
    #|  var proxy = makeTrackedProxy(target, log, true);
    #|  with (proxy) { x = (delete target.x, 42); }
    #|  if (target.x !== 42 || x !== 0) throw new Error('proxy simple assign failed');
    #|  var expected = 'has:x,get:unscopables,has:target,has:x,set:x=42';
    #|  if (log.join(',') !== expected) throw new Error('proxy simple log: ' + log.join(','));
    #|})();
    #|
    #|// Proxy with logical assignments (&&=, ||=, ??=)
    #|(function() {
    #|  var x = 0;
    #|  var log1 = [];
    #|  var t1 = { get x() { delete t1.x; return 2; } };
    #|  with (makeTrackedProxy(t1, log1, true)) { x &&= 3; }
    #|  if (t1.x !== 3 || x !== 0) throw new Error('proxy &&= failed');
    #|  if (log1.join(',') !== 'has:x,get:unscopables,has:x,get:x,has:x,set:x=3') {
    #|    throw new Error('proxy &&= log: ' + log1.join(','));
    #|  }
    #|
    #|  var log2 = [];
    #|  var t2 = { get x() { delete t2.x; return 0; } };
    #|  with (makeTrackedProxy(t2, log2, true)) { x ||= 3; }
    #|  if (t2.x !== 3 || x !== 0) throw new Error('proxy ||= failed');
    #|  if (log2.join(',') !== 'has:x,get:unscopables,has:x,get:x,has:x,set:x=3') {
    #|    throw new Error('proxy ||= log: ' + log2.join(','));
    #|  }
    #|
    #|  var log3 = [];
    #|  var t3 = { get x() { delete t3.x; return undefined; } };
    #|  with (makeTrackedProxy(t3, log3, true)) { x ??= 3; }
    #|  if (t3.x !== 3 || x !== 0) throw new Error('proxy ??= failed');
    #|  if (log3.join(',') !== 'has:x,get:unscopables,has:x,get:x,has:x,set:x=3') {
    #|    throw new Error('proxy ??= log: ' + log3.join(','));
    #|  }
    #|})();
    #|
    #|// Proxy where has returns false: falls back to outer without calling set on proxy
    #|(function() {
    #|  var x = 10;
    #|  var target = {};
    #|  var log = [];
    #|  var proxy = makeTrackedProxy(target, log, true);
    #|  with (proxy) { x = 25; }
    #|  if (x !== 25 || ('x' in target)) throw new Error('proxy fallback failed');
    #|  if (log.join(',') !== 'has:x') throw new Error('proxy fallback log: ' + log.join(','));
    #|})();
    #|
    #|// Proxy set trap returning false: sloppy ignores, strict throws TypeError
    #|(function() {
    #|  var x = 0;
    #|  var target = { x: 1 };
    #|  var log = [];
    #|  var proxy = makeTrackedProxy(target, log, false);
    #|  with (proxy) { var r = (x = 99); }
    #|  if (r !== 99 || target.x !== 1 || x !== 0) throw new Error('proxy sloppy set=false failed');
    #|
    #|  var f;
    #|  with (proxy) { f = function() { 'use strict'; x = 99; }; }
    #|  assertThrows('proxy strict set=false', TypeError, f);
    #|  if (target.x !== 1 || x !== 0) throw new Error('proxy strict set=false mutated');
    #|})();
    #|
    #|// Strict function defined outside with and called from inside with: uses lexical scope
    #|(function() {
    #|  var x = 10;
    #|  var scope = { x: 999 };
    #|  function strictOuter() {
    #|    'use strict';
    #|    x = 20;
    #|    return x;
    #|  }
    #|  var res;
    #|  with (scope) { res = strictOuter(); }
    #|  if (res !== 20 || x !== 20 || scope.x !== 999) {
    #|    throw new Error('strict outer called inside with failed');
    #|  }
    #|})();
    #|
    #|// Strict function defined inside with: simple assign and logical assigns throw ReferenceError if deleted
    #|(function() {
    #|  var x = 0;
    #|  var s1 = { x: 1 };
    #|  var f1;
    #|  with (s1) { f1 = function() { 'use strict'; x = (delete s1.x, 42); }; }
    #|  assertThrows('strict simple assign deleted', ReferenceError, f1);
    #|  if (x !== 0 || ('x' in s1)) throw new Error('strict simple assign mutated');
    #|
    #|  var s2 = { get x() { delete this.x; return 0; } };
    #|  var f2;
    #|  with (s2) { f2 = function() { 'use strict'; x ||= 3; }; }
    #|  assertThrows('strict ||= deleted', ReferenceError, f2);
    #|  if (x !== 0 || ('x' in s2)) throw new Error('strict ||= mutated');
    #|
    #|  var s3 = { get x() { delete this.x; return null; } };
    #|  var f3;
    #|  with (s3) { f3 = function() { 'use strict'; x ??= 3; }; }
    #|  assertThrows('strict ??= deleted', ReferenceError, f3);
    #|  if (x !== 0 || ('x' in s3)) throw new Error('strict ??= mutated');
    #|})();
  let _ = realm.eval(source)
}

///|
test "issue 423: array rest destructuring skips IteratorClose when iterator throws" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  let source =
    #|function makeThrowingIter(throwOnValue) {
    #|  var closed = false;
    #|  var iter = {
    #|    [Symbol.iterator]() { return this; },
    #|    next() {
    #|      if (!throwOnValue) throw new RangeError('next boom');
    #|      return {
    #|        done: false,
    #|        get value() { throw new RangeError('value boom'); }
    #|      };
    #|    },
    #|    return() { closed = true; return { done: true }; }
    #|  };
    #|  return { iter, wasClosed: () => closed };
    #|}
    #|
    #|for (const throwOnValue of [false, true]) {
    #|  const a = makeThrowingIter(throwOnValue);
    #|  let x;
    #|  let caught = false;
    #|  try { [...x] = a.iter; } catch (e) { caught = e instanceof RangeError; }
    #|  if (!caught || a.wasClosed()) {
    #|    throw new Error('ident rest should skip IteratorClose on throw');
    #|  }
    #|
    #|  const b = makeThrowingIter(throwOnValue);
    #|  const obj = {};
    #|  caught = false;
    #|  try { [...obj.x] = b.iter; } catch (e) { caught = e instanceof RangeError; }
    #|  if (!caught || b.wasClosed()) {
    #|    throw new Error('member rest should skip IteratorClose on throw');
    #|  }
    #|}
  let _ = realm.eval(source)
}
