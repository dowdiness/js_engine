///|
// Callback-bearing Array prototype methods (`forEach`, `map`) whose loops are
// owned by the runtime activation coordinator. The frame keeps the observable
// algorithm state here; the executor only supplies the ordinary call request
// that selected the exact intrinsic.

///|
priv enum ArrayIterationKind {
  ArrayForEach
  ArrayMap
}

///|
fn ArrayIterationKind::label(self : ArrayIterationKind) -> String {
  match self {
    ArrayForEach => "forEach"
    ArrayMap => "map"
  }
}

///|
priv struct ExecutorArrayIterationRequest {
  kind : ArrayIterationKind
  this_value : Value
  args : Array[Value]
  loc : @token.Loc
}

///|
fn ExecutorArrayIterationRequest::ExecutorArrayIterationRequest(
  kind~ : ArrayIterationKind,
  this_value~ : Value,
  args~ : Array[Value],
  loc~ : @token.Loc,
) -> ExecutorArrayIterationRequest {
  { kind, this_value, args: args.copy(), loc, }
}

///|
fn value_identity_matches(expected : Value?, actual : Value) -> Bool {
  match (expected, actual) {
    (Some(Object(a)), Object(b)) => physical_equal(a, b)
    _ => false
  }
}

///|
// The setup-time realm capabilities are used only as identity witnesses. No
// property lookup or name admission is performed on the call operand, so a
// replacement, sibling, or user-created method is excluded.
fn executor_array_iteration_request(
  interp : Interpreter,
  callee : Value,
  this_value : Value,
  args : Array[Value],
  loc : @token.Loc,
) -> ExecutorArrayIterationRequest? {
  if value_identity_matches(
      interp.realm_state.canonical_array_for_each.val,
      callee,
    ) {
    Some(
      ExecutorArrayIterationRequest(kind=ArrayForEach, this_value~, args~, loc~),
    )
  } else if value_identity_matches(
      interp.realm_state.canonical_array_map.val,
      callee,
    ) {
    Some(ExecutorArrayIterationRequest(kind=ArrayMap, this_value~, args~, loc~))
  } else {
    None
  }
}

///|
priv enum ExecutorArrayIterationPhase {
  NeedObject
  AwaitLength(Value)
  HaveLengthValue(Value, Value)
  AwaitLengthPrimitive(Value, ExecutorToPrimitiveOperation)
  NeedCallback(Value, Int64)
  NeedIndex(Value, Int64, Value, Value?, Int64)
  AwaitHasProperty(
    Value,
    Int64,
    Value,
    Value?,
    Int64,
    ExecutorDeleteHasPropertyOperation,
  )
  AwaitGet(Value, Int64, Value, Value?, Int64)
  HaveGetValue(Value, Int64, Value, Value?, Int64, Value)
  AwaitCallback(Value, Int64, Value, Value?, Int64)
  HaveCallbackValue(Value, Int64, Value, Value?, Int64, Value)
  Complete
}

///|
priv struct ExecutorArrayIterationFrame {
  request : ExecutorArrayIterationRequest
  mut phase : ExecutorArrayIterationPhase
}

///|
fn ExecutorArrayIterationFrame::ExecutorArrayIterationFrame(
  request : ExecutorArrayIterationRequest,
) -> ExecutorArrayIterationFrame {
  { request, phase: NeedObject, }
}

///|
fn executor_array_iteration_length(
  value : Value,
  interp : Interpreter,
) -> Int64 raise Error {
  to_length_from_value(Some(value), interp=Some(interp))
}

///|
fn ExecutorArrayIterationFrame::begin_length_value(
  self : ExecutorArrayIterationFrame,
  object : Value,
  value : Value,
  interp : Interpreter,
) -> ExecutorActivationStep raise Error {
  if is_js_object(value) {
    let operation = ExecutorToPrimitiveOperation(
      value,
      ExecutorToPrimitiveNumber,
      self.request.loc,
    )
    match operation.step(interp) {
      ExecutorActivationNormal(primitive) => {
        self.phase = NeedCallback(
          object,
          executor_array_iteration_length(primitive, interp),
        )
        self.step_frame(interp)
      }
      step => {
        self.phase = AwaitLengthPrimitive(object, operation)
        step
      }
    }
  } else {
    self.phase = NeedCallback(
      object,
      executor_array_iteration_length(value, interp),
    )
    self.step_frame(interp)
  }
}

///|
fn ExecutorArrayIterationFrame::finish_has_property(
  self : ExecutorArrayIterationFrame,
  object : Value,
  length : Int64,
  callback : Value,
  result : Value?,
  index : Int64,
  has_property : Bool,
) -> ExecutorActivationStep {
  if has_property {
    self.phase = AwaitGet(object, length, callback, result, index)
    executor_activation_managed_property_get(
      object,
      index.to_string(),
      self.request.loc,
    )
  } else {
    self.phase = NeedIndex(object, length, callback, result, index + 1L)
    // Yield the next k to the activation coordinator. In particular, a
    // sparse hole must not recurse through step_frame on the host stack.
    ExecutorActivationContinue
  }
}

///|
fn ExecutorArrayIterationFrame::step_frame(
  self : ExecutorArrayIterationFrame,
  interp : Interpreter,
) -> ExecutorActivationStep raise Error {
  let label = self.request.kind.label()
  match self.phase {
    NeedObject => {
      match self.request.this_value {
        Null | Undefined =>
          raise @errors.TypeError(
            message="Cannot convert undefined or null to object",
          )
        _ => ()
      }
      let object = box_primitive_call_this(
        self.request.this_value,
        interp.realm_state,
      )
      self.phase = AwaitLength(object)
      executor_activation_managed_property_get(
        object,
        "length",
        self.request.loc,
      )
    }
    AwaitLength(_) =>
      raise @errors.InternalError(
        message="\{label} frame stepped while awaiting length",
      )
    HaveLengthValue(object, value) =>
      self.begin_length_value(object, value, interp)
    AwaitLengthPrimitive(object, operation) =>
      match operation.step(interp) {
        ExecutorActivationNormal(primitive) => {
          self.phase = NeedCallback(
            object,
            executor_array_iteration_length(primitive, interp),
          )
          self.step_frame(interp)
        }
        step => {
          self.phase = AwaitLengthPrimitive(object, operation)
          step
        }
      }
    NeedCallback(object, length) => {
      let callback = if self.request.args.length() > 0 {
        self.request.args[0]
      } else {
        Undefined
      }
      guard is_callable(callback) else {
        raise @errors.TypeError(
          message=match self.request.kind {
            ArrayForEach => "callback is not a function"
            ArrayMap => to_js_string(callback) + " is not a function"
          },
        )
      }
      let result = match self.request.kind {
        ArrayForEach => None
        ArrayMap => Some(array_species_create(interp, object, length))
      }
      self.phase = NeedIndex(object, length, callback, result, 0L)
      self.step_frame(interp)
    }
    NeedIndex(object, length, callback, result, index) =>
      if index >= length {
        self.phase = Complete
        match result {
          Some(out) => {
            set_array_like_length(out, length)
            ExecutorActivationNormal(out)
          }
          None => ExecutorActivationNormal(Undefined)
        }
      } else {
        // Sole loop-progress observation for this k; happens before
        // HasProperty and is not repeated when a child suspends.
        interp.observe_execution_step()
        let operation = ExecutorDeleteHasPropertyOperation(
          target=object,
          key=String_(index.to_string()),
          loc=self.request.loc,
        )
        match operation.step(interp) {
          ExecutorActivationNormal(Bool(has_property)) =>
            self.finish_has_property(
              object, length, callback, result, index, has_property,
            )
          step => {
            self.phase = AwaitHasProperty(
              object, length, callback, result, index, operation,
            )
            step
          }
        }
      }
    AwaitHasProperty(object, length, callback, result, index, operation) =>
      match operation.step(interp) {
        ExecutorActivationNormal(Bool(has_property)) =>
          self.finish_has_property(
            object, length, callback, result, index, has_property,
          )
        step => {
          self.phase = AwaitHasProperty(
            object, length, callback, result, index, operation,
          )
          step
        }
      }
    AwaitGet(_, _, _, _, _) =>
      raise @errors.InternalError(
        message="\{label} frame stepped while awaiting Get",
      )
    HaveGetValue(object, length, callback, result, index, value) => {
      let this_arg = if self.request.args.length() > 1 {
        self.request.args[1]
      } else {
        Undefined
      }
      self.phase = AwaitCallback(object, length, callback, result, index)
      ExecutorActivationCall(
        ExecutorCallRequest(
          callee=callback,
          this_value=this_arg,
          args=[value, Number(index.to_double()), object],
          loc=self.request.loc,
        ),
      )
    }
    AwaitCallback(_, _, _, _, _) =>
      raise @errors.InternalError(
        message="\{label} frame stepped while awaiting callback",
      )
    HaveCallbackValue(object, length, callback, result, index, mapped_value) => {
      match result {
        Some(out) =>
          create_data_property_or_throw(interp, out, index, mapped_value)
        None => ()
      }
      self.phase = NeedIndex(object, length, callback, result, index + 1L)
      ExecutorActivationContinue
    }
    Complete =>
      raise @errors.InternalError(
        message="\{label} frame stepped after completion",
      )
  }
}

///|
impl ExecutorActivationFrame for ExecutorArrayIterationFrame with fn step(
  self,
  interp,
) {
  self.step_frame(interp)
}

///|
impl ExecutorActivationFrame for ExecutorArrayIterationFrame with fn deliver_activation_completion(
  self,
  completion,
) {
  let label = self.request.kind.label()
  match completion {
    ExecutorActivationCompletionAbrupt(error) => raise error
    ExecutorActivationCompletionReference(_) =>
      raise @errors.InternalError(
        message="array \{label} received an unexpected binding reference completion",
      )
    ExecutorActivationCompletionNormal(value) =>
      match self.phase {
        AwaitLength(object) => self.phase = HaveLengthValue(object, value)
        AwaitLengthPrimitive(_, operation) =>
          operation.deliver_activation_completion(
            ExecutorActivationCompletionNormal(value),
          )
        AwaitHasProperty(_, _, _, _, _, operation) =>
          operation.deliver_activation_completion(
            ExecutorActivationCompletionNormal(value),
          )
        AwaitGet(object, length, callback, result, index) =>
          self.phase = HaveGetValue(
            object, length, callback, result, index, value,
          )
        AwaitCallback(object, length, callback, result, index) =>
          match self.request.kind {
            ArrayForEach =>
              // Callback result is intentionally discarded.
              self.phase = NeedIndex(
                object,
                length,
                callback,
                result,
                index + 1L,
              )
            ArrayMap =>
              self.phase = HaveCallbackValue(
                object, length, callback, result, index, value,
              )
          }
        NeedObject
        | HaveLengthValue(_, _)
        | NeedCallback(_, _)
        | NeedIndex(_, _, _, _, _)
        | HaveGetValue(_, _, _, _, _, _)
        | HaveCallbackValue(_, _, _, _, _, _)
        | Complete =>
          raise @errors.InternalError(
            message="\{label} frame received an unexpected child completion",
          )
      }
  }
}
