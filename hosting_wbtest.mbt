///|
test "Execution Session integrity policy fails closed unless reusable" {
  assert_true(
    execution_session_state_after_integrity(EngineIntegrity::Reusable)
    is Available,
  )
  assert_true(
    execution_session_state_after_integrity(EngineIntegrity::Discard) is Faulted,
  )
  assert_true(
    execution_session_state_after_integrity(EngineIntegrity::Unknown) is Faulted,
  )
  assert_true(
    execution_session_state_after_integrity(EngineIntegrity::NotApplicable)
    is Faulted,
  )
}

///|
test "Execution Session does not retain delivered Console output" {
  let delivered : Array[String] = []
  let session = Host(console=true).open_session(
    handlers=HostHandlers(
      on_console=Some(output => delivered.push(output.text())),
    ),
  )
  let source =
    #|console.log("first");
    #|console.warn("second");
  session.eval(source)
  json_inspect(delivered, content=["first", "second"])
  assert_eq(session.engine.interp.host.output.length(), 0)

  let discard_session = Host(console=true).open_session()
  discard_session.eval("console.log('discarded')")
  assert_eq(discard_session.engine.interp.host.output.length(), 0)
}

///|
test "Console debug output retains its distinct kind" {
  let delivered : Array[ConsoleOutputKind] = []
  let session = Host(console=true).open_session(
    handlers=HostHandlers(
      on_console=Some(output => delivered.push(output.kind())),
    ),
  )
  session.eval("console.debug('detail'); console.log('ordinary');")
  guard delivered is [debug, log] else {
    fail("expected one debug output followed by one log output")
  }
  assert_true(debug is ConsoleOutputKind::Debug)
  assert_true(log is ConsoleOutputKind::Log)
}

///|
test "Scheduled Turn ID exhaustion faults before scheduling or reuse" {
  let scheduled : Array[TimerTask] = []
  let session = Host(timers=true).open_session(
    handlers=HostHandlers(
      on_timer=Some(schedule => scheduled.push(schedule.task())),
    ),
  )
  session.host_binding.next_scheduled_turn_id = 0x7FFFFFFF - 1
  session.eval("setTimeout(() => {}, 0)")
  assert_eq(scheduled.length(), 1)
  assert_eq(session.host_binding.scheduled_callbacks.length(), 1)
  assert_eq(session.host_binding.next_scheduled_turn_id, 0x7FFFFFFF)
  let exhausted : SessionError? = try {
    session.eval("setTimeout(() => {}, 0)")
    None
  } catch {
    error => Some(error)
  }
  match exhausted {
    Some(SessionError::HostError(capability~, detail~)) => {
      inspect(capability, content="Timer Scheduler")
      assert_true(detail.contains("Scheduled Turn ID space is exhausted"))
    }
    Some(error) => fail("expected HostFailed, got " + Show::to_string(error))
    None => fail("Scheduled Turn allocator reused an exhausted ID")
  }
  assert_eq(scheduled.length(), 1)
  assert_eq(session.host_binding.scheduled_callbacks.length(), 0)
  assert_eq(session.host_binding.next_scheduled_turn_id, 0x7FFFFFFF)
  let rejected : SessionError? = try {
    session.eval("1 + 1")
    None
  } catch {
    error => Some(error)
  }
  match rejected {
    Some(SessionError::Faulted) => ()
    Some(error) =>
      fail("expected SessionFaulted, got " + Show::to_string(error))
    None => fail("faulted Execution Session accepted another Hosted Turn")
  }
}
