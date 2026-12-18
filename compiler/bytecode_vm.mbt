///|
using @runtime {type EnvironmentSlot}

///|
priv struct BytecodeForInState {
  keys : Array[String]
  mut index : Int32
}

///|
priv enum BytecodeContinuation {
  PushValue
  UpdateLocalAfterNumericConversion(Int32, @ast.UpdateOp, Bool)
  PushBindingReference
  PushReceiverAndValue(Value)
  NoStackChange
  AppendArraySpread
  AppendArgumentSpread
}

///|
priv struct BytecodeFrame {
  func_def : BytecodeFunction
  verified_func_def : VerifiedBytecodeFunction?
  candidate_child_materializer : CandidateChildMaterializer?
  preparation : BytecodePreparation
  stack : Array[Value]
  binding_references : Array[@runtime.ResolvedBindingReference]
  arg_lists : Array[Array[Value]]
  for_in_iters : Array[BytecodeForInState]
  locals : Array[Value]
  env_slots : Array[EnvironmentSlot]
  mut env : Environment
  handlers : Array[BytecodeHandler]
  ctx : ExecContext
  mut ip : Int32
  mut completion : Value
  mut optional_chain_short_circuited : Bool
  mut pending_continuation : BytecodeContinuation?
  candidate_route_activation : CandidateRouteActivation?
  mut candidate_route_completed : Bool
  mut realm_state : @runtime.RealmState?
}

///|
priv enum BytecodeFrameStep {
  BytecodeFrameNormal(Value)
  BytecodeFrameReturn(Value)
  BytecodeFrameSuspensionReady(BytecodeSuspension)
}

///|
fn BytecodeFrame::BytecodeFrame(
  verified_func_def : VerifiedBytecodeFunction,
  env : Environment,
  ctx : ExecContext,
  direct_args~ : ArrayView[Value]? = None,
) -> BytecodeFrame raise Error {
  let func_def = verified_func_def.function
  let locals = Array::make(func_def.local_slot_count, Value::Undefined)
  match direct_args {
    Some(args) =>
      // Fast path: iterate params forward so last occurrence wins (duplicate params).
      for j, param in func_def.params {
        match func_def.local_indices.get(param) {
          Some(slot) => locals[slot] = args.get(j).unwrap_or(Value::Undefined)
          None => ()
        }
      }
    None =>
      for i, name in func_def.local_names {
        if string_array_contains(func_def.params, name) && env.has(name) {
          locals[i] = env.get(name)
        }
      }
  }
  let env_slots : Array[EnvironmentSlot] = []
  {
    func_def,
    verified_func_def: Some(verified_func_def),
    candidate_child_materializer: None,
    preparation: verified_func_def.preparation,
    stack: [],
    binding_references: [],
    arg_lists: [],
    for_in_iters: [],
    locals,
    env_slots,
    env,
    ctx,
    ip: 0,
    completion: Value::Undefined,
    optional_chain_short_circuited: false,
    pending_continuation: None,
    handlers: [],
    candidate_route_activation: None,
    candidate_route_completed: false,
    realm_state: None,
  }
}

///|
fn BytecodeFrame::candidate(
  execution : CandidateBytecodeExecution,
  env : Environment,
  ctx : ExecContext,
  route_activation : CandidateRouteActivation,
  direct_args~ : ArrayView[Value]? = None,
) -> BytecodeFrame raise Error {
  let func_def = execution.bytecode.function
  let locals = Array::make(func_def.local_slot_count, Value::Undefined)
  match direct_args {
    Some(args) =>
      for j, param in func_def.params {
        match func_def.local_indices.get(param) {
          Some(slot) => locals[slot] = args.get(j).unwrap_or(Value::Undefined)
          None => ()
        }
      }
    None =>
      for i, name in func_def.local_names {
        if string_array_contains(func_def.params, name) && env.has(name) {
          locals[i] = env.get(name)
        }
      }
  }
  {
    func_def,
    verified_func_def: None,
    candidate_child_materializer: Some(execution.child_materializer),
    preparation: func_def.preparation,
    stack: [],
    binding_references: [],
    arg_lists: [],
    for_in_iters: [],
    locals,
    env_slots: [],
    env,
    ctx,
    ip: 0,
    completion: Value::Undefined,
    optional_chain_short_circuited: false,
    pending_continuation: None,
    handlers: [],
    candidate_route_activation: Some(route_activation),
    candidate_route_completed: false,
    realm_state: None,
  }
}

///|
fn start_candidate_bytecode_frame(
  interp : Interpreter,
  frame : BytecodeFrame,
) -> BytecodeFrame raise Error {
  errdefer frame.complete_candidate_route(false)
  match frame.func_def.activation_kind {
    ScriptRootActivation => {
      if frame.func_def.env_slot_names.length() > 0 {
        frame.bind_env_slots()
      }
      frame.hoist_function_decls(interp)
    }
    FunctionActivation => {
      if frame.func_def.needs_own_env {
        frame.hoist_env_var_bindings(interp)
        frame.hoist_lexical_bindings()
        if frame.func_def.env_slot_names.length() > 0 {
          frame.bind_env_slots()
        }
      }
      // Candidate children retain their own typed selection even when the
      // bytecode activation does not need an additional lexical environment.
      // Function declarations still need to be materialized into the frame's
      // local slots or enclosing environment before the first instruction.
      frame.hoist_function_decls(interp)
    }
  }
  frame
}

///|
priv struct BytecodeExecutorCode {
  func_def : VerifiedBytecodeFunction
}

///|
fn BytecodeExecutorCode::BytecodeExecutorCode(
  func_def~ : VerifiedBytecodeFunction,
) -> BytecodeExecutorCode {
  { func_def, }
}

///|
fn start_bytecode_frame(
  interp : Interpreter,
  ctx : ExecContext,
  env : Environment,
  func_def : VerifiedBytecodeFunction,
  direct_args : ArrayView[Value]?,
) -> BytecodeFrame raise Error {
  let frame = BytecodeFrame(func_def, env, ctx, direct_args~)
  // needs_own_env=false implies all four hoist calls are provably no-ops.
  match frame.func_def.activation_kind {
    ScriptRootActivation => {
      // Runtime preparation owns root var/lexical setup. The VM still
      // materializes verified function declarations and binds captured slots.
      if frame.func_def.env_slot_names.length() > 0 {
        frame.bind_env_slots()
      }
      frame.hoist_function_decls(interp)
    }
    FunctionActivation =>
      if frame.func_def.needs_own_env {
        frame.hoist_env_var_bindings(interp)
        frame.hoist_lexical_bindings()
        if frame.func_def.env_slot_names.length() > 0 {
          frame.bind_env_slots()
        }
        frame.hoist_function_decls(interp)
      }
  }
  frame
}

///|
impl @runtime.ExecutorCode for BytecodeExecutorCode with fn start(
  self,
  interp,
  prepared,
) {
  let frame = start_bytecode_frame(
    interp,
    prepared.context(),
    prepared.environment(),
    self.func_def,
    Some(prepared.arguments()),
  )
  frame as &@runtime.ExecutorActivationFrame
}

///|
fn BytecodeFrame::publish_suspension(
  self : BytecodeFrame,
  suspension : BytecodeSuspension,
) -> @runtime.ExecutorActivationStep raise Error {
  guard self.pending_continuation is None else {
    raise @errors.InternalError(
      message="bytecode frame already has a pending continuation",
    )
  }
  self.pending_continuation = Some(suspension.continuation)
  suspension.request
}

///|
impl @runtime.ExecutorActivationFrame for BytecodeFrame with fn step(
  self,
  interp,
) {
  // Cross the neutral seam only at completion or an explicit suspension point.
  // #631 will add the first suspension result; continuing one opcode at a time
  // would make executor-neutral dispatch part of the bytecode inner loop.
  let step = {
    errdefer self.complete_candidate_route(false)
    self.step_bytecode(interp)
  }
  match step {
    BytecodeFrameNormal(value) => {
      self.complete_candidate_route(true)
      @runtime.executor_activation_normal(value)
    }
    BytecodeFrameReturn(value) => {
      self.complete_candidate_route(true)
      @runtime.executor_activation_return(value)
    }
    BytecodeFrameSuspensionReady(suspension) =>
      self.publish_suspension(suspension)
  }
}

///|
fn BytecodeFrame::apply_activation_resume_decision(
  self : BytecodeFrame,
  decision : BytecodeActivationResumeDecision,
) -> Unit raise Error {
  match decision {
    BytecodeResumePushValue(value) => self.stack.push(value)
    BytecodeResumeUpdateLocal(slot, next_value, result) => {
      self.locals[slot] = next_value
      self.stack.push(result)
    }
    BytecodeResumePushBindingReference(reference) =>
      self.binding_references.push(reference)
    BytecodeResumePushReceiverAndValue(receiver, value) => {
      self.stack.push(receiver)
      self.stack.push(value)
    }
    BytecodeResumeNoStackChange => ()
    BytecodeResumeAppendArraySpread(spread_values) =>
      @runtime.apply_array_literal_spread(self.peek(), spread_values)
    BytecodeResumeAppendArgumentSpread(spread_values) => {
      let args = self.current_arg_list()
      for spread_value in spread_values {
        args.push(spread_value)
      }
    }
  }
}

///|
impl @runtime.ExecutorActivationFrame for BytecodeFrame with fn deliver_activation_completion(
  self,
  completion,
) {
  errdefer self.complete_candidate_route(false)
  let continuation = match self.pending_continuation {
    Some(continuation) => continuation
    None =>
      raise @errors.InternalError(
        message="bytecode activation result has no pending consumer",
      )
  }
  self.pending_continuation = None
  try {
    let decision = reduce_bytecode_resume(continuation, completion)
    self.apply_activation_resume_decision(decision)
  } catch {
    error => ignore(self.transfer_completion(ThrowCompletion(error)))
  }
}

///|
fn BytecodeFrame::complete_candidate_route(
  self : BytecodeFrame,
  normal : Bool,
) -> Unit raise Error {
  match self.candidate_route_activation {
    Some(activation) if !self.candidate_route_completed => {
      self.candidate_route_completed = true
      candidate_route_complete(
        activation,
        if normal {
          CandidateRouteNormal
        } else {
          CandidateRouteAbrupt
        },
      )
    }
    _ => ()
  }
}

///|
fn BytecodeFrame::bind_env_slots(self : BytecodeFrame) -> Unit raise Error {
  for name in self.func_def.env_slot_names {
    match self.env.resolve_slot(name) {
      Some(slot) => self.env_slots.push(slot)
      None =>
        raise @errors.InternalError(
          message="bytecode env slot binding missing for '\{name}'",
        )
    }
  }
}

///|
fn BytecodeFrame::read_env_slot(
  self : BytecodeFrame,
  slot : Int32,
) -> Value raise Error {
  self.env_slots[slot].read()
}

///|
fn BytecodeFrame::initialize_env_slot(
  self : BytecodeFrame,
  slot : Int32,
  value : Value,
) -> Unit {
  self.env_slots[slot].initialize(value)
}

///|
fn BytecodeFrame::assign_env_slot(
  self : BytecodeFrame,
  slot : Int32,
  value : Value,
  strict : Bool,
) -> Unit raise Error {
  self.env_slots[slot].assign(value, strict~)
}

///|
fn BytecodeFrame::pop(self : BytecodeFrame) -> Value raise Error {
  match self.stack.pop() {
    Some(value) => value
    None => raise @errors.InternalError(message="bytecode stack underflow")
  }
}

///|
fn BytecodeFrame::peek(self : BytecodeFrame) -> Value raise Error {
  guard self.stack.length() > 0 else {
    raise @errors.InternalError(message="bytecode stack underflow")
  }
  self.stack[self.stack.length() - 1]
}

///|
fn pop_args(
  frame : BytecodeFrame,
  arg_count : Int32,
) -> Array[Value] raise Error {
  let args = Array::make(arg_count, Value::Undefined)
  for i = arg_count - 1; i >= 0; i = i - 1 {
    args[i] = frame.pop()
  }
  args
}

///|
fn BytecodeFrame::current_arg_list(
  self : BytecodeFrame,
) -> Array[Value] raise Error {
  guard self.arg_lists.length() > 0 else {
    raise @errors.InternalError(message="bytecode argument list underflow")
  }
  self.arg_lists[self.arg_lists.length() - 1]
}

///|
fn BytecodeFrame::pop_dynamic_args(
  self : BytecodeFrame,
) -> Array[Value] raise Error {
  match self.arg_lists.pop() {
    Some(args) => args
    None =>
      raise @errors.InternalError(message="bytecode argument list underflow")
  }
}

///|
fn BytecodeFrame::hoist_env_var_bindings(
  self : BytecodeFrame,
  interp : Interpreter,
) -> Unit raise Error {
  // The env-hoist set (var-declared names that did not become local slots) is
  // precomputed at lowering on the IR (issue #325); iterate it instead of
  // re-walking source metadata and re-filtering on every call.
  for name in self.func_def.env_var_hoist_names {
    interp.define_compiled_binding(
      self.env,
      VarKind,
      name,
      Value::Undefined,
      false,
    )
  }
}

///|
fn BytecodeFrame::hoist_lexical_bindings(
  self : BytecodeFrame,
) -> Unit raise Error {
  for binding in self.preparation.lexical_bindings {
    // Runtime owns the mutable binding and TDZ operations.  The source
    // location remains attached to the immutable fact for diagnostics and
    // future source-aware runtime errors, but is not an executable AST edge.
    ignore(binding.loc)
    match binding.kind {
      BytecodeLet => self.env.def_let_tdz_if_absent(binding.name)
      BytecodeConst => self.env.def_const_tdz_if_absent(binding.name)
    }
  }
}

///|
fn BytecodeFrame::define_function_decl(
  self : BytecodeFrame,
  interp : Interpreter,
  name : String,
  child_index : Int32,
) -> Unit raise Error {
  let func = match self.candidate_child_materializer {
    Some(_) => self.candidate_child_value(interp, child_index, self.env)
    None => {
      let child = self.verified_func_def.unwrap().child(child_index)
      make_bytecode_func(child, self.env, self.ctx)
    }
  }
  match local_index_from_names(self.func_def.local_names, name) {
    Some(slot) => self.locals[slot] = func
    None => interp.define_compiled_binding(self.env, VarKind, name, func, true)
  }
}

///|
fn BytecodeFrame::candidate_child_value(
  self : BytecodeFrame,
  interp : Interpreter,
  child_index : Int32,
  closure : Environment,
) -> Value raise Error {
  let child_materializer = match self.candidate_child_materializer {
    Some(child_materializer) => child_materializer
    None =>
      raise @errors.InternalError(
        message="candidate child requested without a materializer",
      )
  }
  (child_materializer.materialize)(interp, child_index, closure)
}

///|
fn BytecodeFrame::hoist_function_decls(
  self : BytecodeFrame,
  interp : Interpreter,
) -> Unit raise Error {
  for declaration in self.preparation.function_declarations {
    // The declaration location is retained for source-aware diagnostics; the
    // VM consumes only the immutable name/index fact and the verified child.
    ignore(declaration.loc)
    self.define_function_decl(interp, declaration.name, declaration.child_index)
  }
}

///|
fn ensure_bytecode_signature_validated(
  verified_func_def : VerifiedBytecodeFunction,
) -> Unit raise Error {
  match verified_func_def.preparation.signature_validation {
    Some(_) => ()
    None =>
      raise @errors.InternalError(
        message="verified bytecode function has no canonical signature facts",
      )
  }
}

///|
fn make_bytecode_func(
  verified_func_def : VerifiedBytecodeFunction,
  closure : Environment,
  enclosing_ctx : ExecContext,
) -> Value raise Error {
  let func_def = verified_func_def.function
  ensure_bytecode_signature_validated(verified_func_def)
  let strict = enclosing_ctx.strict || func_def.body_has_use_strict
  @runtime.make_prepared_executor_function(
    func_def.name,
    func_def.params,
    closure,
    strict,
    BytecodeExecutorCode(func_def=verified_func_def),
    verified_func_def.preparation.activation_capability,
    source_text=func_def.source_text,
    rest_param=func_def.rest_param,
    define_arguments_object=func_def.needs_arguments_object,
    needs_own_environment=func_def.needs_own_env,
  )
}

///|
fn make_named_bytecode_func(
  func_def : VerifiedBytecodeFunction,
  closure : Environment,
  enclosing_ctx : ExecContext,
  name : String,
) -> Value raise Error {
  let self_name_env = Environment::new(parent=Some(closure))
  let func = make_bytecode_func(func_def, self_name_env, enclosing_ctx)
  self_name_env.def(name, func, FunctionNameBinding)
  func
}

///|
fn make_bytecode_method_func(
  verified_func_def : VerifiedBytecodeFunction,
  closure : Environment,
  enclosing_ctx : ExecContext,
  home_object : Value,
) -> Value raise Error {
  let func_def = verified_func_def.function
  ensure_bytecode_signature_validated(verified_func_def)
  let strict = enclosing_ctx.strict || func_def.body_has_use_strict
  let method_env = Environment::new(
    parent=Some(closure),
    scope_kind=MethodHome(home_object),
  )
  @runtime.make_prepared_executor_function(
    func_def.name,
    func_def.params,
    method_env,
    strict,
    BytecodeExecutorCode(func_def=verified_func_def),
    verified_func_def.preparation.activation_capability,
    source_text=func_def.source_text,
    rest_param=func_def.rest_param,
    constructable=false,
    call_self_name=func_def.call_self_name,
    define_arguments_object=func_def.needs_arguments_object,
    needs_own_environment=func_def.needs_own_env,
  )
}

///|
fn make_bytecode_arrow_func(
  verified_func_def : VerifiedBytecodeFunction,
  closure : Environment,
  enclosing_ctx : ExecContext,
) -> Value raise Error {
  let func_def = verified_func_def.function
  ensure_bytecode_signature_validated(verified_func_def)
  let strict = enclosing_ctx.strict || func_def.body_has_use_strict
  @runtime.make_prepared_executor_arrow_function(
    func_def.params,
    closure,
    strict,
    BytecodeExecutorCode(func_def=verified_func_def),
    verified_func_def.preparation.activation_capability,
    source_text=func_def.source_text,
    rest_param=func_def.rest_param,
  )
}

///|
fn run_bytecode_function(
  interp : Interpreter,
  ctx : ExecContext,
  env : Environment,
  func_def : VerifiedBytecodeFunction,
  direct_args~ : ArrayView[Value]? = None,
) -> BytecodeRunResult raise Error {
  let frame = start_bytecode_frame(interp, ctx, env, func_def, direct_args)
  match
    interp.run_executor_activation_coordinator(
      frame as &@runtime.ExecutorActivationFrame,
    ) {
    @runtime.ExecutorActivationNormal(value) => BytecodeNormal(value)
    @runtime.ExecutorActivationReturn(value) => BytecodeReturn(value)
    @runtime.ExecutorActivationContinue =>
      raise @errors.InternalError(
        message="executor activation coordinator returned continue",
      )
    @runtime.ExecutorActivationCall(_) =>
      raise @errors.InternalError(
        message="executor activation coordinator returned a pending call",
      )
    @runtime.ExecutorActivationConstruct(_) =>
      raise @errors.InternalError(
        message="executor activation coordinator returned a pending construct",
      )
    @runtime.ExecutorActivationPropertyGet(_) =>
      raise @errors.InternalError(
        message="executor activation coordinator returned a pending property get",
      )
    @runtime.ExecutorActivationPropertyKey(_)
    | @runtime.ExecutorActivationComputedPropertyGet(_) =>
      raise @errors.InternalError(
        message="executor activation coordinator returned a pending computed property operation",
      )
    @runtime.ExecutorActivationPropertySet(_) =>
      raise @errors.InternalError(
        message="executor activation coordinator returned a pending property set",
      )
    @runtime.ExecutorActivationPropertyUpdate(_) =>
      raise @errors.InternalError(
        message="executor activation coordinator returned a pending property update",
      )
    @runtime.ExecutorActivationCoercingAddition(_) =>
      raise @errors.InternalError(
        message="executor activation coordinator returned a pending coercing addition",
      )
    @runtime.ExecutorActivationCoercingRelational(_) =>
      raise @errors.InternalError(
        message="executor activation coordinator returned a pending coercing relational operation",
      )
    @runtime.ExecutorActivationCoercingSubtraction(_) =>
      raise @errors.InternalError(
        message="executor activation coordinator returned a pending coercing subtraction",
      )
    @runtime.ExecutorActivationCoercingMultiplicative(_) =>
      raise @errors.InternalError(
        message="executor activation coordinator returned a pending coercing multiplicative operation",
      )
    @runtime.ExecutorActivationNumericConversion(_) =>
      raise @errors.InternalError(
        message="executor activation coordinator returned a pending numeric conversion",
      )
    @runtime.ExecutorActivationPropertyDelete(_) =>
      raise @errors.InternalError(
        message="executor activation coordinator returned a pending property delete",
      )
    @runtime.ExecutorActivationIterableSpread(_) =>
      raise @errors.InternalError(
        message="executor activation coordinator returned a pending iterable spread",
      )
    @runtime.ExecutorActivationCopyDataProperties(_) =>
      raise @errors.InternalError(
        message="executor activation coordinator returned a pending CopyDataProperties",
      )
    @runtime.ExecutorActivationBinding(_) =>
      raise @errors.InternalError(
        message="executor activation coordinator returned a pending binding resolution",
      )
    @runtime.ExecutorActivationBindingReference(_)
    | @runtime.ExecutorActivationBindingReferenceAccess(_)
    | @runtime.ExecutorActivationBindingUpdate(_)
    | @runtime.ExecutorActivationReference(_) =>
      raise @errors.InternalError(
        message="executor activation coordinator returned a pending binding reference",
      )
  }
}

///|
fn BytecodeFrame::step_bytecode(
  frame : BytecodeFrame,
  interp : Interpreter,
) -> BytecodeFrameStep raise Error {
  frame.realm_state = Some(interp.realm_state)
  while true {
    return frame.run_instructions(interp) catch {
      error => {
        ignore(frame.transfer_completion(ThrowCompletion(error)))
        continue
      }
    }
  } nobreak {
    fail("unreachable bytecode dispatch exit")
  }
}

///|
fn BytecodeFrame::run_instructions(
  frame : BytecodeFrame,
  interp : Interpreter,
) -> BytecodeFrameStep raise Error {
  let code = frame.func_def.code
  let code_len = code.length()
  guard frame.ip < code_len else {
    return BytecodeFrameNormal(frame.completion)
  }
  let stack = frame.stack
  let locals = frame.locals
  let ctx = frame.ctx
  while frame.ip < code_len {
    let env = frame.env
    let instr = code[frame.ip]
    frame.ip += 1
    match instr {
      EnterHandler(kind, target, end) => {
        frame.handlers.push(
          BytecodeHandler(
            kind,
            frame.ip,
            target,
            end,
            env,
            stack.length(),
            frame.binding_references.length(),
            frame.arg_lists.length(),
            frame.for_in_iters.copy(),
            frame.optional_chain_short_circuited,
          ),
        )
        match kind {
          LexicalScope(bindings) => {
            let scope = Environment::new(parent=Some(env))
            for binding in bindings {
              let kind = match binding.kind {
                BytecodeLet => @runtime.LetBinding
                BytecodeConst => @runtime.ConstBinding
              }
              scope.def_tdz(binding.name, kind)
            }
            frame.env = scope
          }
          _ => ()
        }
      }
      CreatePerIterationEnvironment => {
        guard frame.handlers.last() is Some(handler) else {
          raise @errors.InternalError(
            message="iteration environment has no scope",
          )
        }
        guard handler.kind is LexicalScope(bindings) else {
          raise @errors.InternalError(
            message="iteration environment has no lexical scope",
          )
        }
        let scope = Environment::new(parent=Some(handler.env))
        for binding in bindings {
          scope.def(binding.name, env.get(binding.name), @runtime.LetBinding)
        }
        frame.env = scope
      }
      LeaveHandler(target) =>
        match
          frame.transfer_completion(
            JumpCompletion(
              target,
              frame.completion,
              frame.for_in_iters.length(),
            ),
          ) {
          Some(step) => return step
          None => ()
        }
      ResumeCompletion(_) => {
        let handler = frame.handlers.pop().unwrap()
        frame.env = handler.env
        let pending = match handler.phase {
          Finalizing(completion) => completion
          _ =>
            raise @errors.InternalError(
              message="finally resumed without pending completion",
            )
        }
        match frame.transfer_completion(pending) {
          Some(step) => return step
          None => ()
        }
      }
      ObserveStatement(_) | ObserveExpression(_) =>
        // Finalization already verifies every observation source reference and
        // its required role. Execution only owns the step-accounting barrier.
        interp.observe_execution_step()
      LoadConst(value) => stack.push(value)
      LoadUndefined => stack.push(Value::Undefined)
      LoadThis => stack.push(@runtime.eval_this_value(env))
      LoadNewTarget => stack.push(@runtime.eval_new_target_value(env))
      LoadSuperProperty(prop, loc) =>
        stack.push(interp.eval_super_property(env, prop, loc))
      LoadSuperComputed(loc) => {
        let key = frame.pop()
        stack.push(interp.eval_super_computed_property(env, key, loc))
      }
      LoadDirectEvalCallee =>
        match
          @runtime.begin_executor_binding_direct_eval(
            interp,
            ctx,
            env,
            @token.Loc::default(),
          ) {
          @runtime.ExecutorBindingCompleted(value) => stack.push(value)
          @runtime.ExecutorBindingSuspended(request) =>
            return suspend_bytecode(
              continuation=PushValue,
              request=@runtime.executor_activation_binding_request(request),
            )
        }
      LoadName(name) =>
        match
          @runtime.begin_executor_binding_load(
            interp,
            ctx,
            env,
            name,
            @token.Loc::default(),
          ) {
          @runtime.ExecutorBindingCompleted(value) => stack.push(value)
          @runtime.ExecutorBindingSuspended(request) =>
            return suspend_bytecode(
              continuation=PushValue,
              request=@runtime.executor_activation_binding_request(request),
            )
        }
      StoreName(name) => {
        let value = frame.pop()
        match
          @runtime.begin_executor_binding_store(
            interp,
            ctx,
            env,
            name,
            value,
            @token.Loc::default(),
          ) {
          @runtime.ExecutorBindingCompleted(result) => stack.push(result)
          @runtime.ExecutorBindingSuspended(request) =>
            return suspend_bytecode(
              continuation=PushValue,
              request=@runtime.executor_activation_binding_request(request),
            )
        }
      }
      ResolveNameReference(name) =>
        return suspend_bytecode(
          continuation=PushBindingReference,
          request=@runtime.executor_activation_binding_reference_resolution(
            ctx,
            env,
            name,
            @token.Loc::default(),
          ),
        )
      GetNameReference => {
        let reference = frame.binding_references
          .last()
          .unwrap_or_else(() => {
            fail("bytecode binding reference stack underflow")
          })
        return suspend_bytecode(
          continuation=PushValue,
          request=@runtime.executor_activation_binding_reference_get(reference),
        )
      }
      StoreNameReference => {
        let value = frame.pop()
        let reference = frame.binding_references
          .pop()
          .unwrap_or_else(() => {
            fail("bytecode binding reference stack underflow")
          })
        return suspend_bytecode(
          continuation=PushValue,
          request=@runtime.executor_activation_binding_reference_put(
            reference, value,
          ),
        )
      }
      DropNameReference => {
        let _ = frame.binding_references
          .pop()
          .unwrap_or_else(() => {
            fail("bytecode binding reference stack underflow")
          })
      }
      LoadLocal(slot) => stack.push(locals[slot])
      StoreLocal(slot) => {
        let value = match stack.pop() {
          Some(value) => value
          None =>
            raise @errors.InternalError(message="bytecode stack underflow")
        }
        locals[slot] = value
        stack.push(value)
      }
      LoadEnvSlot(slot) => stack.push(frame.read_env_slot(slot))
      StoreEnvSlot(slot) => {
        let value = match stack.pop() {
          Some(value) => value
          None =>
            raise @errors.InternalError(message="bytecode stack underflow")
        }
        frame.assign_env_slot(slot, value, frame.ctx.strict)
        stack.push(value)
      }
      DefineBinding(kind, name, has_initializer) => {
        let value = frame.pop()
        interp.define_compiled_binding(env, kind, name, value, has_initializer)
      }
      DefineLocal(slot, has_initializer) => {
        let value = frame.pop()
        if has_initializer {
          locals[slot] = value
        }
      }
      DefineEnvSlot(slot, has_initializer) => {
        let value = frame.pop()
        if has_initializer {
          frame.initialize_env_slot(slot, value)
        }
      }
      SetCompletion =>
        match stack.pop() {
          Some(value) => frame.completion = value
          None =>
            raise @errors.InternalError(message="bytecode stack underflow")
        }
      SetCompletionValue(value) => frame.completion = value
      Pop =>
        match stack.pop() {
          Some(_) => ()
          None =>
            raise @errors.InternalError(message="bytecode stack underflow")
        }
      Dup => stack.push(frame.peek())
      BinaryOp(Add, BinaryExpression, loc) => {
        let right = frame.pop()
        let left = frame.pop()
        match @runtime.begin_executor_coercing_addition(left, right, loc) {
          @runtime.ExecutorCoercingAdditionCompleted(value) => stack.push(value)
          @runtime.ExecutorCoercingAdditionSuspended(request) =>
            return suspend_bytecode(
              continuation=PushValue,
              request=@runtime.executor_activation_coercing_addition_request(
                request,
              ),
            )
        }
      }
      BinaryOp(Sub, BinaryExpression, loc) => {
        let right = frame.pop()
        let left = frame.pop()
        match @runtime.begin_executor_coercing_subtraction(left, right, loc) {
          @runtime.ExecutorCoercingSubtractionCompleted(value) =>
            stack.push(value)
          @runtime.ExecutorCoercingSubtractionSuspended(request) =>
            return suspend_bytecode(
              continuation=PushValue,
              request=@runtime.executor_activation_coercing_subtraction_request(
                request,
              ),
            )
        }
      }
      BinaryOp(Mul, BinaryExpression, loc) => {
        let right = frame.pop()
        let left = frame.pop()
        match
          @runtime.begin_executor_coercing_multiplicative(
            @runtime.ExecutorMultiplicativeOperator::ExecutorMultiplicativeMultiply,
            left,
            right,
            loc,
          ) {
          @runtime.ExecutorCoercingMultiplicativeCompleted(value) =>
            stack.push(value)
          @runtime.ExecutorCoercingMultiplicativeSuspended(request) =>
            return suspend_bytecode(
              continuation=PushValue,
              request=@runtime.executor_activation_coercing_multiplicative_request(
                request,
              ),
            )
        }
      }
      BinaryOp(Div, BinaryExpression, loc) => {
        let right = frame.pop()
        let left = frame.pop()
        match
          @runtime.begin_executor_coercing_multiplicative(
            @runtime.ExecutorMultiplicativeOperator::ExecutorMultiplicativeDivide,
            left,
            right,
            loc,
          ) {
          @runtime.ExecutorCoercingMultiplicativeCompleted(value) =>
            stack.push(value)
          @runtime.ExecutorCoercingMultiplicativeSuspended(request) =>
            return suspend_bytecode(
              continuation=PushValue,
              request=@runtime.executor_activation_coercing_multiplicative_request(
                request,
              ),
            )
        }
      }
      BinaryOp(Mod, BinaryExpression, loc) => {
        let right = frame.pop()
        let left = frame.pop()
        match
          @runtime.begin_executor_coercing_multiplicative(
            @runtime.ExecutorMultiplicativeOperator::ExecutorMultiplicativeRemainder,
            left,
            right,
            loc,
          ) {
          @runtime.ExecutorCoercingMultiplicativeCompleted(value) =>
            stack.push(value)
          @runtime.ExecutorCoercingMultiplicativeSuspended(request) =>
            return suspend_bytecode(
              continuation=PushValue,
              request=@runtime.executor_activation_coercing_multiplicative_request(
                request,
              ),
            )
        }
      }
      BinaryOp(Lt, BinaryExpression, loc) => {
        let right = frame.pop()
        let left = frame.pop()
        match
          @runtime.begin_executor_coercing_relational(
            left,
            right,
            loc,
            @runtime.ExecutorRelationalOperator::ExecutorRelationalLessThan,
          ) {
          @runtime.ExecutorCoercingRelationalCompleted(value) =>
            stack.push(value)
          @runtime.ExecutorCoercingRelationalSuspended(request) =>
            return suspend_bytecode(
              continuation=PushValue,
              request=@runtime.executor_activation_coercing_relational_request(
                request,
              ),
            )
        }
      }
      BinaryOp(Gt, BinaryExpression, loc) => {
        let right = frame.pop()
        let left = frame.pop()
        match
          @runtime.begin_executor_coercing_relational(
            left,
            right,
            loc,
            @runtime.ExecutorRelationalOperator::ExecutorRelationalGreaterThan,
          ) {
          @runtime.ExecutorCoercingRelationalCompleted(value) =>
            stack.push(value)
          @runtime.ExecutorCoercingRelationalSuspended(request) =>
            return suspend_bytecode(
              continuation=PushValue,
              request=@runtime.executor_activation_coercing_relational_request(
                request,
              ),
            )
        }
      }
      BinaryOp(GtEq, BinaryExpression, loc) => {
        let right = frame.pop()
        let left = frame.pop()
        match
          @runtime.begin_executor_coercing_relational(
            left,
            right,
            loc,
            @runtime.ExecutorRelationalOperator::ExecutorRelationalGreaterThanOrEqual,
          ) {
          @runtime.ExecutorCoercingRelationalCompleted(value) =>
            stack.push(value)
          @runtime.ExecutorCoercingRelationalSuspended(request) =>
            return suspend_bytecode(
              continuation=PushValue,
              request=@runtime.executor_activation_coercing_relational_request(
                request,
              ),
            )
        }
      }
      BinaryOp(LtEq, BinaryExpression, loc) => {
        let right = frame.pop()
        let left = frame.pop()
        match
          @runtime.begin_executor_coercing_relational(
            left,
            right,
            loc,
            @runtime.ExecutorRelationalOperator::ExecutorRelationalLessThanOrEqual,
          ) {
          @runtime.ExecutorCoercingRelationalCompleted(value) =>
            stack.push(value)
          @runtime.ExecutorCoercingRelationalSuspended(request) =>
            return suspend_bytecode(
              continuation=PushValue,
              request=@runtime.executor_activation_coercing_relational_request(
                request,
              ),
            )
        }
      }
      BinaryOp(op, _, loc) => {
        let right = match stack.pop() {
          Some(value) => value
          None =>
            raise @errors.InternalError(message="bytecode stack underflow")
        }
        let left = match stack.pop() {
          Some(value) => value
          None =>
            raise @errors.InternalError(message="bytecode stack underflow")
        }
        stack.push(
          @runtime.eval_binary_op(op, left, right, loc, interp=Some(interp)),
        )
      }
      UnaryValueOp(op, loc) => {
        let value = frame.pop()
        stack.push(@runtime.eval_unary_value_op(op, value, loc))
      }
      TypeofName(name) =>
        match
          @runtime.begin_executor_binding_typeof(
            interp,
            ctx,
            env,
            name,
            @token.Loc::default(),
          ) {
          @runtime.ExecutorBindingCompleted(value) => stack.push(value)
          @runtime.ExecutorBindingSuspended(request) =>
            return suspend_bytecode(
              continuation=PushValue,
              request=@runtime.executor_activation_binding_request(request),
            )
        }
      DeleteName(name) =>
        stack.push(@runtime.eval_delete_identifier(interp, ctx, env, name))
      DeleteProperty(prop) => {
        let obj = frame.pop()
        match
          @runtime.begin_executor_property_delete_static(
            interp,
            obj,
            prop,
            ctx.strict,
            @token.Loc::default(),
          ) {
          @runtime.ExecutorPropertyDeleteCompleted(value) => stack.push(value)
          @runtime.ExecutorPropertyDeleteSuspended(request) =>
            return suspend_bytecode(
              continuation=PushValue,
              request=@runtime.executor_activation_property_delete_request(
                request,
              ),
            )
        }
      }
      DeleteComputed => {
        let key = frame.pop()
        let obj = frame.pop()
        match
          @runtime.begin_executor_property_delete_computed(
            interp,
            obj,
            key,
            ctx.strict,
            @token.Loc::default(),
          ) {
          @runtime.ExecutorPropertyDeleteCompleted(value) => stack.push(value)
          @runtime.ExecutorPropertyDeleteSuspended(request) =>
            return suspend_bytecode(
              continuation=PushValue,
              request=@runtime.executor_activation_property_delete_request(
                request,
              ),
            )
        }
      }
      AppendTemplate(tail) => {
        let value = frame.pop()
        let acc = frame.pop()
        match acc {
          String_(prefix) =>
            stack.push(
              Value::String_(
                prefix +
                @runtime.to_js_string(value, interp=Some(interp)) +
                tail,
              ),
            )
          _ =>
            raise @errors.InternalError(
              message="bytecode template accumulator was not a string",
            )
        }
      }
      MakeTemplateObject(strings) => {
        let site_key = frame.func_def.template_cache_key_prefix +
          ":" +
          (frame.ip - 1).to_string()
        stack.push(interp.get_cached_tagged_template_object(site_key, strings))
      }
      MakeRegExp(pattern, flags) =>
        stack.push(
          (interp.stdlib_hooks.make_regexp_object)(
            interp.realm_state,
            pattern,
            flags,
          ),
        )
      SetFunctionName(name) => {
        let value = frame.pop()
        @runtime.set_function_name(value, name)
        stack.push(value)
      }
      UpdateName(name, op, prefix, loc) =>
        match
          @runtime.begin_executor_binding_update(
            interp, ctx, env, name, op, prefix, loc,
          ) {
          @runtime.ExecutorBindingUpdateCompleted(value) => stack.push(value)
          @runtime.ExecutorBindingUpdateSuspended(request) =>
            return suspend_bytecode(
              continuation=PushValue,
              request=@runtime.executor_activation_binding_update_request(
                request,
              ),
            )
        }
      UpdateLocal(slot, op, prefix, loc) =>
        match
          @runtime.begin_executor_numeric_conversion(interp, locals[slot], loc) {
          @runtime.ExecutorNumericConversionCompleted(value) => {
            // A synchronous update needs no general activation-resume decision.
            // Both paths use the same validated runtime-owned numeric plan.
            let plan = plan_bytecode_local_update(op, prefix, value)
            locals[slot] = plan.assigned_value()
            stack.push(plan.expression_value())
          }
          @runtime.ExecutorNumericConversionSuspended(request) =>
            return suspend_bytecode(
              continuation=UpdateLocalAfterNumericConversion(slot, op, prefix),
              request=@runtime.executor_activation_numeric_conversion_request(
                request,
              ),
            )
        }
      UpdateEnvSlot(slot, op, prefix) => {
        let old_number = @runtime.to_number(
          frame.read_env_slot(slot),
          interp=Some(interp),
        )
        let plan = @runtime.plan_numeric_update(old_number, op, prefix)
        frame.assign_env_slot(slot, plan.assigned_value(), frame.ctx.strict)
        stack.push(plan.expression_value())
      }
      UpdateProperty(prop, op, prefix, member_loc, loc) => {
        let obj = frame.pop()
        return suspend_bytecode(
          continuation=PushValue,
          request=match op {
            Increment =>
              @runtime.executor_activation_property_increment(
                obj,
                prop,
                prefix,
                member_loc,
                loc,
                ctx.strict,
              )
            Decrement =>
              @runtime.executor_activation_property_decrement(
                obj,
                prop,
                prefix,
                member_loc,
                loc,
                ctx.strict,
              )
          },
        )
      }
      UpdateComputed(op, prefix, member_loc, loc) => {
        let key = frame.pop()
        let obj = frame.pop()
        match key {
          String_(property_name) =>
            return suspend_bytecode(
              continuation=PushValue,
              request=match op {
                Increment =>
                  @runtime.executor_activation_property_increment(
                    obj,
                    property_name,
                    prefix,
                    member_loc,
                    loc,
                    ctx.strict,
                  )
                Decrement =>
                  @runtime.executor_activation_property_decrement(
                    obj,
                    property_name,
                    prefix,
                    member_loc,
                    loc,
                    ctx.strict,
                  )
              },
            )
          _ =>
            stack.push(
              interp.eval_update_computed_property(
                ctx, obj, key, op, prefix, member_loc, loc,
              ),
            )
        }
      }
      Jump(target) => frame.ip = target
      JumpIfFalse(target) => {
        let cond = match stack.pop() {
          Some(value) => value
          None =>
            raise @errors.InternalError(message="bytecode stack underflow")
        }
        if !@runtime.is_truthy(cond) {
          frame.ip = target
        }
      }
      JumpIfFalseKeep(target) => {
        let cond = frame.peek()
        if !@runtime.is_truthy(cond) {
          frame.ip = target
        }
      }
      JumpIfTrueKeep(target) => {
        let cond = frame.peek()
        if @runtime.is_truthy(cond) {
          frame.ip = target
        }
      }
      JumpIfNotNullishKeep(target) =>
        match frame.peek() {
          Null | Undefined => ()
          _ => frame.ip = target
        }
      BeginOptionalChain => frame.optional_chain_short_circuited = false
      MarkOptionalChainShortCircuit =>
        frame.optional_chain_short_circuited = true
      JumpIfNotOptionalChainShortCircuitKeep(target) =>
        if !frame.optional_chain_short_circuited {
          frame.ip = target
        }
      EndOptionalChain => frame.optional_chain_short_circuited = false
      StartForIn => {
        let obj = frame.pop()
        frame.for_in_iters.push({
          keys: @runtime.collect_for_in_keys(obj, interp),
          index: 0,
        })
      }
      ForInNext(target) => {
        guard frame.for_in_iters.length() > 0 else {
          raise @errors.InternalError(
            message="bytecode for-in iterator underflow",
          )
        }
        let state = frame.for_in_iters[frame.for_in_iters.length() - 1]
        if state.index >= state.keys.length() {
          let _ = frame.for_in_iters.pop()
          frame.ip = target
        } else {
          let key = state.keys[state.index]
          state.index += 1
          stack.push(Value::String_(key))
        }
      }
      EndForIn =>
        match frame.for_in_iters.pop() {
          Some(_) => ()
          None =>
            raise @errors.InternalError(
              message="bytecode for-in iterator underflow",
            )
        }
      MakeArray(count) => {
        let elements = pop_args(frame, count)
        stack.push(@runtime.make_array(elements))
      }
      MakeArrayWithHoles(count, hole_idxs) => {
        let elements = pop_args(frame, count)
        stack.push(@runtime.make_array_with_holes(elements, hole_idxs))
      }
      StartArray => stack.push(@runtime.make_array([]))
      ArrayPushValue => {
        let value = frame.pop()
        @runtime.apply_array_literal_element(frame.peek(), value)
      }
      ArrayPushSpread(loc) => {
        let value = frame.pop()
        match @runtime.begin_executor_iterable_spread(value, loc) {
          @runtime.ExecutorIterableSpreadCompleted(spread_values) =>
            @runtime.apply_array_literal_spread(frame.peek(), spread_values)
          @runtime.ExecutorIterableSpreadSuspended(request) =>
            return suspend_bytecode(
              continuation=AppendArraySpread,
              request=@runtime.executor_activation_iterable_spread_request(
                request,
              ),
            )
        }
      }
      ArrayPushHole => @runtime.apply_array_literal_hole(frame.peek())
      StartArgs => frame.arg_lists.push([])
      ArgPushValue => {
        let value = frame.pop()
        let args = frame.current_arg_list()
        args.push(value)
      }
      ArgPushSpread(loc) => {
        let value = frame.pop()
        match @runtime.begin_executor_iterable_spread(value, loc) {
          @runtime.ExecutorIterableSpreadCompleted(spread_values) => {
            let args = frame.current_arg_list()
            for spread_value in spread_values {
              args.push(spread_value)
            }
          }
          @runtime.ExecutorIterableSpreadSuspended(request) =>
            return suspend_bytecode(
              continuation=AppendArgumentSpread,
              request=@runtime.executor_activation_iterable_spread_request(
                request,
              ),
            )
        }
      }
      MakeObject(keys) => {
        let values = pop_args(frame, keys.length())
        let properties : Map[String, Value] = Map([])
        for i, key in keys {
          properties[key] = values[i]
        }
        let prototype = interp.realm_state.get_obj_proto()
        stack.push(
          @runtime.make_object(
            properties,
            prototype,
            Ordinary,
            "Object",
            Map([]),
            true,
          ),
        )
      }
      StartObject => {
        let prototype = interp.realm_state.get_obj_proto()
        stack.push(
          @runtime.make_object(
            Map([]),
            prototype,
            Ordinary,
            "Object",
            Map([]),
            true,
          ),
        )
      }
      ObjectSetStatic(key) => {
        let value = frame.pop()
        @runtime.apply_object_literal_static_data_property(
          frame.peek(),
          key,
          value,
        )
      }
      ObjectSetStaticGetter(key) => {
        let getter = frame.pop()
        @runtime.apply_object_literal_accessor_property(
          frame.peek(),
          Value::String_(key),
          getter,
          true,
        )
      }
      ObjectSetStaticSetter(key) => {
        let setter = frame.pop()
        @runtime.apply_object_literal_accessor_property(
          frame.peek(),
          Value::String_(key),
          setter,
          false,
        )
      }
      ObjectSetComputedGetter => {
        let getter = frame.pop()
        let key = frame.pop()
        @runtime.apply_object_literal_accessor_property(
          frame.peek(),
          key,
          getter,
          true,
        )
      }
      ObjectSetComputedSetter => {
        let setter = frame.pop()
        let key = frame.pop()
        @runtime.apply_object_literal_accessor_property(
          frame.peek(),
          key,
          setter,
          false,
        )
      }
      ToPropertyKey(loc) => {
        let key = frame.pop()
        match @runtime.begin_executor_property_key(key, loc) {
          @runtime.ExecutorPropertyKeyCompleted(property_key) =>
            stack.push(property_key)
          @runtime.ExecutorPropertyKeySuspended(request) =>
            return suspend_bytecode(
              continuation=PushValue,
              request=@runtime.executor_activation_property_key_request(request),
            )
        }
      }
      ObjectSetComputed => {
        let value = frame.pop()
        let key = frame.pop()
        @runtime.apply_object_literal_data_property(frame.peek(), key, value)
      }
      ObjectSpread(loc) => {
        let source = frame.pop()
        match
          @runtime.begin_executor_copy_data_properties(
            interp,
            frame.peek(),
            source,
            [],
            loc,
          ) {
          @runtime.ExecutorCopyDataPropertiesCompleted => ()
          @runtime.ExecutorCopyDataPropertiesSuspended(request) =>
            return suspend_bytecode(
              continuation=NoStackChange,
              request=@runtime.executor_activation_copy_data_properties_request(
                request,
              ),
            )
        }
      }
      ObjectSetProto => {
        let value = frame.pop()
        @runtime.apply_object_literal_proto_property(frame.peek(), value)
      }
      MakeFunction(index) =>
        match frame.candidate_child_materializer {
          Some(_) => stack.push(frame.candidate_child_value(interp, index, env))
          None => {
            let child = frame.verified_func_def.unwrap().child(index)
            stack.push(make_bytecode_func(child, env, ctx))
          }
        }
      MakeNamedFunction(index, name) =>
        match frame.candidate_child_materializer {
          Some(_) => stack.push(frame.candidate_child_value(interp, index, env))
          None => {
            let child = frame.verified_func_def.unwrap().child(index)
            stack.push(make_named_bytecode_func(child, env, ctx, name))
          }
        }
      MakeMethodFunction(index) => {
        let home_object = frame.peek()
        match frame.candidate_child_materializer {
          Some(_) => {
            let method_env = Environment::new(
              parent=Some(env),
              scope_kind=MethodHome(home_object),
            )
            stack.push(frame.candidate_child_value(interp, index, method_env))
          }
          None => {
            let child = frame.verified_func_def.unwrap().child(index)
            stack.push(make_bytecode_method_func(child, env, ctx, home_object))
          }
        }
      }
      MakeComputedMethodFunction(index) => {
        guard stack.length() >= 2 else {
          raise @errors.InternalError(
            message="bytecode computed method missing home object",
          )
        }
        let home_object = stack[stack.length() - 2]
        match frame.candidate_child_materializer {
          Some(_) => {
            let method_env = Environment::new(
              parent=Some(env),
              scope_kind=MethodHome(home_object),
            )
            stack.push(frame.candidate_child_value(interp, index, method_env))
          }
          None => {
            let child = frame.verified_func_def.unwrap().child(index)
            stack.push(make_bytecode_method_func(child, env, ctx, home_object))
          }
        }
      }
      MakeArrowFunction(index) =>
        match frame.candidate_child_materializer {
          Some(_) => stack.push(frame.candidate_child_value(interp, index, env))
          None => {
            let child = frame.verified_func_def.unwrap().child(index)
            stack.push(make_bytecode_arrow_func(child, env, ctx))
          }
        }
      DeclareFunction(name, _) => ignore(name)
      GetProperty(prop, loc) => {
        let obj = frame.pop()
        return suspend_bytecode(
          continuation=PushValue,
          request=@runtime.executor_activation_property_get(obj, prop, loc),
        )
      }
      GetComputed(loc) => {
        let key = frame.pop()
        let obj = frame.pop()
        match @runtime.begin_executor_computed_property_get(obj, key, loc) {
          @runtime.ExecutorComputedPropertyGetCompleted(value) =>
            stack.push(value)
          @runtime.ExecutorComputedPropertyGetSuspended(step) =>
            return suspend_bytecode(continuation=PushValue, request=step)
        }
      }
      ReadPropertyForAssign(prop, loc) => {
        let receiver = frame.peek()
        return suspend_bytecode(
          continuation=PushValue,
          request=@runtime.executor_activation_property_get(receiver, prop, loc),
        )
      }
      ReadComputedForAssign(loc) => {
        let key = frame.pop()
        let obj = frame.pop()
        match
          @runtime.executor_activation_computed_property_get_if_admitted(
            obj, key, loc,
          ) {
          Some(step) => {
            stack.push(obj)
            stack.push(key)
            return suspend_bytecode(continuation=PushValue, request=step)
          }
          None => {
            if obj is Null {
              raise @errors.TypeError(message="Cannot read properties of null")
            }
            if obj is Undefined {
              raise @errors.TypeError(
                message="Cannot read properties of undefined",
              )
            }
            let prop_key = @runtime.to_property_key(key, interp=Some(interp))
            let current = interp.get_computed_property(obj, prop_key, loc)
            stack.push(obj)
            stack.push(prop_key)
            stack.push(current)
          }
        }
      }
      DropPropertyAssignReference => {
        let current = frame.pop()
        let _ = frame.pop()
        stack.push(current)
      }
      DropComputedAssignReference => {
        let current = frame.pop()
        let _ = frame.pop()
        let _ = frame.pop()
        stack.push(current)
      }
      SetProperty(prop, loc) => {
        let value = frame.pop()
        let obj = frame.pop()
        return suspend_bytecode(
          continuation=PushValue,
          request=@runtime.executor_activation_property_set(
            obj,
            prop,
            value,
            loc,
            ctx.strict,
          ),
        )
      }
      SetComputed(loc) => {
        let value = frame.pop()
        let key = frame.pop()
        let obj = frame.pop()
        match
          @runtime.begin_executor_computed_property_set(
            obj,
            key,
            value,
            loc,
            ctx.strict,
          ) {
          @runtime.ExecutorComputedPropertySetCompleted(result) =>
            stack.push(result)
          @runtime.ExecutorComputedPropertySetSuspended(step) =>
            return suspend_bytecode(continuation=PushValue, request=step)
        }
      }
      SetForInProperty(prop, loc) => {
        let obj = frame.pop()
        let value = frame.pop()
        stack.push(
          interp.set_property(obj, prop, value, loc, strict=ctx.strict),
        )
      }
      SetForInComputed(loc) => {
        let key = frame.pop()
        let obj = frame.pop()
        let value = frame.pop()
        stack.push(
          interp.set_computed_property(obj, key, value, loc, strict=ctx.strict),
        )
      }
      AssignDestructure(plan) => {
        let value = frame.pop()
        stack.push(interp.eval_destructure_assign_plan(ctx, plan, value, env))
      }
      PreparePropertyCall(prop, loc) => {
        let receiver = frame.pop()
        return suspend_bytecode(
          continuation=PushReceiverAndValue(receiver),
          request=@runtime.executor_activation_property_get(receiver, prop, loc),
        )
      }
      PreparePlainPropertyCall(prop, loc) => {
        let receiver = frame.pop()
        return suspend_bytecode(
          continuation=PushReceiverAndValue(receiver),
          request=@runtime.executor_activation_property_get(receiver, prop, loc),
        )
      }
      PrepareComputedCall(loc) => {
        let key = frame.pop()
        let obj = frame.pop()
        match @runtime.begin_executor_computed_call_preparation(obj, key, loc) {
          @runtime.ExecutorComputedCallPreparationCompleted(callee) => {
            stack.push(obj)
            stack.push(callee)
          }
          @runtime.ExecutorComputedCallPreparationSuspended(request) =>
            return suspend_bytecode(
              continuation=PushReceiverAndValue(obj),
              request=@runtime.executor_activation_computed_property_get_request(
                request,
              ),
            )
        }
      }
      PrepareSuperPropertyCall(prop, loc) => {
        let (receiver, callee) = interp.eval_super_property_call_reference(
          env, prop, loc,
        )
        stack.push(receiver)
        stack.push(callee)
      }
      PrepareSuperComputedCall(loc) => {
        let key = frame.pop()
        let (receiver, callee) = interp.eval_super_computed_call_reference(
          env, key, loc,
        )
        stack.push(receiver)
        stack.push(callee)
      }
      CallDirectEval(loc) => {
        let args = frame.pop_dynamic_args()
        let callee = frame.pop()
        stack.push(
          interp.call_direct_eval_or_shadowed(
            callee,
            args,
            env,
            loc,
            caller_strict=ctx.strict,
          ),
        )
      }
      Call(arg_count, loc) => {
        let args = pop_args(frame, arg_count)
        let callee = frame.pop()
        return suspend_bytecode(
          continuation=PushValue,
          request=@runtime.executor_activation_call(
            callee,
            Value::Undefined,
            args,
            loc,
          ),
        )
      }
      CallWithReceiver(arg_count, loc) => {
        let args = pop_args(frame, arg_count)
        let callee = frame.pop()
        let receiver = frame.pop()
        return suspend_bytecode(
          continuation=PushValue,
          request=@runtime.executor_activation_call(callee, receiver, args, loc),
        )
      }
      CallSpread(loc) => {
        let args = frame.pop_dynamic_args()
        let callee = frame.pop()
        return suspend_bytecode(
          continuation=PushValue,
          request=@runtime.executor_activation_call(
            callee,
            Value::Undefined,
            args,
            loc,
          ),
        )
      }
      CallSpreadWithReceiver(loc) => {
        let args = frame.pop_dynamic_args()
        let callee = frame.pop()
        let receiver = frame.pop()
        return suspend_bytecode(
          continuation=PushValue,
          request=@runtime.executor_activation_call(callee, receiver, args, loc),
        )
      }
      Construct(arg_count, loc) => {
        let args = pop_args(frame, arg_count)
        let ctor = frame.pop()
        return suspend_bytecode(
          continuation=PushValue,
          request=@runtime.executor_activation_construct(ctor, args, loc),
        )
      }
      ConstructSpread(loc) => {
        let args = frame.pop_dynamic_args()
        let ctor = frame.pop()
        return suspend_bytecode(
          continuation=PushValue,
          request=@runtime.executor_activation_construct(ctor, args, loc),
        )
      }
      Return => return BytecodeFrameReturn(frame.pop())
      ReturnThroughHandler =>
        match frame.transfer_completion(ReturnCompletion(frame.pop())) {
          Some(step) => return step
          None => ()
        }
      Throw => {
        let value = frame.pop()
        @runtime.raise_js_exception(interp.realm_state, value)
      }
    }
  }
  BytecodeFrameNormal(frame.completion)
}

///|
// Each nested finalizer owns the completion that it may resume or replace.
priv enum BytecodeCompletion {
  JumpCompletion(Int32, Value, Int32)
  ReturnCompletion(Value)
  ThrowCompletion(Error)
}

///|
priv struct BytecodeHandler {
  kind : BytecodeHandlerKind
  start : Int32
  handler_ip : Int32
  end : Int32
  env : Environment
  stack_depth : Int32
  reference_depth : Int32
  args_depth : Int32
  for_in_snapshot : Array[BytecodeForInState]
  optional_chain_short_circuited : Bool
  mut phase : BytecodeHandlerPhase
}

///|
fn BytecodeHandler::BytecodeHandler(
  kind : BytecodeHandlerKind,
  start : Int32,
  handler_ip : Int32,
  end : Int32,
  env : Environment,
  stack_depth : Int32,
  reference_depth : Int32,
  args_depth : Int32,
  for_in_snapshot : Array[BytecodeForInState],
  optional_chain_short_circuited : Bool,
) -> BytecodeHandler {
  {
    kind,
    start,
    handler_ip,
    end,
    env,
    stack_depth,
    reference_depth,
    args_depth,
    for_in_snapshot,
    optional_chain_short_circuited,
    phase: Protected,
  }
}

///|
fn BytecodeFrame::transfer_completion(
  self : BytecodeFrame,
  completion : BytecodeCompletion,
) -> BytecodeFrameStep? raise Error {
  match completion {
    ThrowCompletion(error) => {
      if self.realm_state is Some(realm_state) {
        @runtime.record_source_failure_location(
          realm_state,
          error,
          self.func_def.instruction_loc(self.ip - 1),
        )
      }
      if error is @errors.InternalError(_) ||
        !@runtime.is_js_catchable_error(error) {
        raise error
      }
    }
    _ => ()
  }
  while self.handlers.length() > 0 {
    let handler = self.handlers.last().unwrap()
    let decision = bytecode_handler_decision(handler, completion)
    match decision {
      Stay(target, value, depth) => {
        while self.for_in_iters.length() > depth {
          ignore(self.for_in_iters.pop())
        }
        self.ip = target
        self.completion = value
        return None
      }
      _ => ()
    }
    while self.stack.length() > handler.stack_depth {
      ignore(self.stack.pop())
    }
    while self.binding_references.length() > handler.reference_depth {
      ignore(self.binding_references.pop())
    }
    while self.arg_lists.length() > handler.args_depth {
      ignore(self.arg_lists.pop())
    }
    // A labeled exit may already have removed enumeration frames. Restore the
    // live iterator objects while finally runs; its completion can override the exit.
    self.for_in_iters.clear()
    self.for_in_iters.append(handler.for_in_snapshot)
    self.env = handler.env
    self.optional_chain_short_circuited = handler.optional_chain_short_circuited
    match decision {
      Catch(name, error) => {
        handler.phase = Catching
        self.env = Environment::new(parent=Some(handler.env))
        match name {
          Some(name) =>
            self.env.def(
              name,
              @runtime.js_error_to_value_with_env(error, Some(handler.env)),
              @runtime.LetBinding,
            )
          None => ()
        }
        self.ip = handler.handler_ip
        self.completion = Value::Undefined
        return None
      }
      RunFinally(pending) => {
        handler.phase = Finalizing(pending)
        self.ip = handler.handler_ip
        self.completion = Value::Undefined
        return None
      }
      Stay(_, _, _) | Unwind => ()
    }
    ignore(self.handlers.pop())
  }
  match completion {
    JumpCompletion(target, value, depth) => {
      while self.for_in_iters.length() > depth {
        ignore(self.for_in_iters.pop())
      }
      self.ip = target
      self.completion = value
      None
    }
    ReturnCompletion(value) => Some(BytecodeFrameReturn(value))
    ThrowCompletion(error) => raise error
  }
}

///|
priv enum BytecodeHandlerPhase {
  Protected
  Catching
  Finalizing(BytecodeCompletion)
}

///|
priv enum BytecodeHandlerDecision {
  Stay(Int32, Value, Int32)
  Catch(String?, Error)
  RunFinally(BytecodeCompletion)
  Unwind
}

///|
// Select the next action without changing frame state or performing guest work.
fn bytecode_handler_decision(
  handler : BytecodeHandler,
  completion : BytecodeCompletion,
) -> BytecodeHandlerDecision {
  let is_protected = handler.phase is Protected
  match completion {
    JumpCompletion(target, value, depth) if target >=
      (if is_protected { handler.start } else { handler.handler_ip }) &&
      target < (if is_protected { handler.handler_ip } else { handler.end }) =>
      return Stay(target, value, depth)
    _ => ()
  }
  match (handler.phase, handler.kind, completion) {
    (Protected, CatchHandler(name), ThrowCompletion(error)) =>
      Catch(name, error)
    (Protected, FinallyHandler, _) => RunFinally(completion)
    _ => Unwind
  }
}
