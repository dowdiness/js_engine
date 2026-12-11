///|
test "Engine diagnostic classifies timer queue dispatch failures" {
  let diagnostic = timer_dispatch_diagnostic(
    Failure::Failure("invalid timer queue policy transition"),
  )
  inspect(diagnostic.kind(), content="internal-error")
  inspect(diagnostic.operation(), content="timer-checkpoint")
  inspect(diagnostic.phase(), content="timer-dispatch")
  inspect(diagnostic.source_name() is None, content="true")
  inspect(diagnostic.integrity() is EngineIntegrity::Discard, content="true")
  inspect(
    diagnostic.retained_effects() is RetainedEffects::Unknown,
    content="true",
  )
  inspect(diagnostic.pending_jobs() is PendingJobs::Unknown, content="true")
}
