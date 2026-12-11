///|
const PROTOCOL_VERSION = 1

///|
#export_name("playground_run")
pub fn playground_run(source : String, source_id : String) -> String {
  let response = try {
    let (output, result) = @js_engine.run(source, source_name=source_id)
    completed_response(output, result)
  } catch {
    @js_engine.EngineError(diagnostic) => failed_response(diagnostic)
  }
  response.stringify()
}

///|
fn completed_response(output : Array[String], result : String) -> Json {
  Json::object({
    "protocolVersion": Json::number(
      PROTOCOL_VERSION.to_double(),
      repr=PROTOCOL_VERSION.to_string(),
    ),
    "kind": Json::string("completed"),
    "output": Json::array(output.map(value => Json::string(value))),
    "result": Json::string(result),
  })
}

///|
fn failed_response(diagnostic : @js_engine.Diagnostic) -> Json {
  Json::object({
    "protocolVersion": Json::number(
      PROTOCOL_VERSION.to_double(),
      repr=PROTOCOL_VERSION.to_string(),
    ),
    "kind": Json::string("failed"),
    "output": Json::array([]),
    "partialOutputAvailable": Json::boolean(false),
    "diagnostic": diagnostic_json(diagnostic),
  })
}

///|
fn diagnostic_json(diagnostic : @js_engine.Diagnostic) -> Json {
  Json::object({
    "failureKind": Json::string(diagnostic.kind.to_string()),
    "message": Json::string(diagnostic.message),
    "operation": Json::string(diagnostic.operation.to_string()),
    "phase": Json::string(diagnostic.phase.to_string()),
    "sourceId": optional_string_json(diagnostic.source_name),
    "location": optional_location_json(diagnostic.location),
    "engineIntegrity": Json::string(diagnostic.integrity.to_string()),
    "retainedEffects": Json::string(diagnostic.retained_effects.to_string()),
    "pendingJobs": Json::string(diagnostic.pending_jobs.to_string()),
  })
}

///|
fn optional_string_json(value : String?) -> Json {
  match value {
    Some(value) => Json::string(value)
    None => Json::null()
  }
}

///|
fn optional_location_json(value : @js_engine.SourceLocation?) -> Json {
  match value {
    Some(location) => {
      let end = match location.end {
        Some(position) => position_json(position)
        None => Json::null()
      }
      Json::object({ "start": position_json(location.start), "end": end })
    }
    None => Json::null()
  }
}

///|
fn position_json(position : @js_engine.SourcePosition) -> Json {
  Json::object({
    "line": Json::number(
      position.line.to_double(),
      repr=position.line.to_string(),
    ),
    "column": Json::number(
      position.column.to_double(),
      repr=position.column.to_string(),
    ),
    "offset": Json::number(
      position.offset.to_double(),
      repr=position.offset.to_string(),
    ),
  })
}
