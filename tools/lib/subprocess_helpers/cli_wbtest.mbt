///|
test "repo_default_path resolves defaults from native build executable path" {
  let path = repo_default_path(
    "tools/_build/native/debug/build/cmd/generate_unicode_id_tables/generate_unicode_id_tables.exe",
    "src/internal/frontend/lexer/unicode_id.mbt",
  )
  assert_true(path.has_suffix("/src/internal/frontend/lexer/unicode_id.mbt"))
  assert_true(@fs.path_exists(path))
}
