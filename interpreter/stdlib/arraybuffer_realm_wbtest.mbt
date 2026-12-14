///| Whitebox tests for direct ArrayBuffer backing-store ownership on ObjectKind.

///|
test "ArrayBuffer backing store and detached state are instance-isolated" {
  let buffer_a = make_arraybuffer_object(4, Value::Null)
  let buffer_b = make_arraybuffer_object(4, Value::Null)
  guard buffer_a is Object({ kind: ArrayBuffer(data_a), .. }) else {
    fail("buffer A missing ArrayBufferData")
  }
  guard buffer_b is Object({ kind: ArrayBuffer(data_b), .. }) else {
    fail("buffer B missing ArrayBufferData")
  }

  data_a.bytes[0] = b'\x2a'
  assert_eq(data_b.bytes[0], b'\x00')

  assert_true(@runtime.detach_arraybuffer_value(buffer_a))
  assert_true(data_a.detached)
  assert_eq(data_a.bytes.length(), 0)
  assert_false(data_b.detached)
  assert_eq(data_b.bytes.length(), 4)
}
