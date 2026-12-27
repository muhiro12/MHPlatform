#!/usr/bin/env bash
set -euo pipefail

argument_count=$#
if [[ $argument_count -ne 0 ]]; then
  echo "This script does not accept arguments." >&2
  exit 2
fi

script_directory=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
repository_root=$(cd "$script_directory/../.." && pwd)
cd "$repository_root"

source "$repository_root/ci_scripts/lib/ci_runs.sh"

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo "This script must run inside a git repository." >&2
  exit 1
fi

start_run "$repository_root"
echo "CI run artifacts: $RUN_ROOT"

start_epoch=$(date +%s)
start_time_display=$(date +"%Y-%m-%d %H:%M:%S %z")
start_time_iso=$(date +"%Y-%m-%dT%H:%M:%S%z")

overall_result="success"
run_note="Evaluating local changes to determine required CI steps for MHPlatform."
failed_step=""
failed_log=""
executed_steps=()

finalize_run_artifacts() {
  local exit_code=$1
  set +e

  local end_epoch
  local end_time_display
  local end_time_iso
  local duration_seconds
  local executed_steps_markdown

  end_epoch=$(date +%s)
  end_time_display=$(date +"%Y-%m-%d %H:%M:%S %z")
  end_time_iso=$(date +"%Y-%m-%dT%H:%M:%S%z")
  duration_seconds=$((end_epoch - start_epoch))

  if [[ $exit_code -ne 0 ]]; then
    overall_result="failure"
    run_note="A required step failed. Review failure details and logs."
  fi

  if [[ ${#executed_steps[@]} -eq 0 ]]; then
    executed_steps_markdown="- No build/test steps were executed."
  else
    executed_steps_markdown=""
    local executed_step
    for executed_step in "${executed_steps[@]}"; do
      executed_steps_markdown+="- ${executed_step}"$'\n'
    done
    executed_steps_markdown=${executed_steps_markdown%$'\n'}
  fi

  write_summary \
    "$start_time_display" \
    "$end_time_display" \
    "$overall_result" \
    "$run_note" \
    "$executed_steps_markdown" \
    "$failed_step" \
    "$failed_log" || true

  write_meta \
    "$start_time_iso" \
    "$end_time_iso" \
    "$duration_seconds" \
    "$overall_result" \
    "$run_note" \
    "$failed_step" \
    "$failed_log" || true

  prune_old_runs 5 || true
}

trap 'finalize_run_artifacts "$?"' EXIT

log_command "$0" "$@"

should_force_all=false
if [[ "${CI_RUN_FORCE_ALL:-0}" == "1" || "${CI_RUN_FORCE_ALL:-}" == "true" ]]; then
  should_force_all=true
fi

run_step() {
  local step_identifier=$1
  local step_description=$2
  shift 2

  executed_steps+=("$step_description")
  echo "Running ${step_description}."

  if ! run_and_capture "$step_identifier" "$@"; then
    failed_step="$step_description"
    failed_log="$LAST_LOG_PATH"
    overall_result="failure"
    run_note="A required step failed. Review failure details and logs."
    return 1
  fi

  return 0
}

check_log_for_local_warnings() {
  local step_description=$1
  local log_path=$2
  local warning_identifier=$3

  executed_steps+=("$step_description")

  local escaped_repository_root
  escaped_repository_root=$(printf '%s' "$repository_root" | sed 's/[][(){}.^$+*?|\\/]/\\&/g')

  local warning_report_path="$LOG_DIR/${warning_identifier}.log"
  local warning_pattern="^${escaped_repository_root}/(Sources/|Tests/|Example/|Fixtures/Consumers/|Package\\.swift:).*warning:"

  local warnings
  if warnings=$(grep -En "$warning_pattern" "$log_path"); then
    printf '%s\n' "$warnings" >"$warning_report_path"
    echo "Local compiler warnings were detected." >&2
    cat "$warning_report_path" >&2
    failed_step="$step_description"
    failed_log="$warning_report_path"
    overall_result="failure"
    run_note="A required step failed. Review failure details and logs."
    return 1
  elif [[ $? -ne 1 ]]; then
    echo "Could not check compiler warnings in $log_path." >&2
    failed_step="$step_description"
    failed_log="$log_path"
    return 1
  fi

  return 0
}

needs_swiftlint=false
needs_package_build=false
needs_package_tests=false
needs_consumer_fixtures=false
needs_validator_tests=false

if $should_force_all; then
  echo "Running full verification set."
  needs_swiftlint=true
  needs_package_build=true
  needs_package_tests=true
  needs_consumer_fixtures=true
  needs_validator_tests=true
  run_note="Executed full CI verification for MHPlatform."
else
  changed_files=$(
    {
      git diff --name-only --cached
      git diff --name-only
      git ls-files --others --exclude-standard
    } | sed '/^$/d' | sort -u
  )

  if [[ -z "$changed_files" ]]; then
    echo "No local changes detected."
    run_note="No local changes detected. Build/test steps were skipped."
    exit 0
  fi

  if grep -Eq '^(Sources/|Tests/|Tools/.*\.swift$|Example/|Fixtures/Consumers/|Package\.swift$|Package\.resolved$|\.swiftlint\.yml$)' <<<"$changed_files"; then
    needs_swiftlint=true
  fi

  if grep -Eq '^(Sources/|Example/|Package\.swift$|Package\.resolved$)' <<<"$changed_files"; then
    needs_package_build=true
  fi

  if grep -Eq '^(Sources/|Tests/|Package\.swift$|Package\.resolved$)' <<<"$changed_files"; then
    needs_package_tests=true
  fi

  if grep -Eq '^(Sources/|Package\.swift$|Package\.resolved$|README\.md$|Designs/|Fixtures/Consumers/|ci_scripts/)' <<<"$changed_files"; then
    needs_consumer_fixtures=true
  fi

  if grep -Eq \
    -e '^Sources/(MHAnnouncements|MHRemoteConfig|MHRemoteUpdate)/' \
    -e '^Sources/MHHouseAds/MHHouseAdCatalog\.swift$' \
    -e '^Tools/RemoteConfigValidator\.swift$' \
    -e '^ci_scripts/tasks/(build|test)_remote_config_validator\.sh$' \
    -e '^ci_scripts/tests/test_remote_config_validator\.py$' <<<"$changed_files"; then
    needs_validator_tests=true
  fi

  if ! $needs_swiftlint && ! $needs_package_build && ! $needs_package_tests && ! $needs_consumer_fixtures && ! $needs_validator_tests; then
    echo "No package verification inputs changed."
    run_note="No package verification inputs changed. Build/test steps were skipped."
    exit 0
  fi

  run_note="Executed required CI steps for MHPlatform based on local changes."
fi

if $needs_swiftlint; then
  run_step \
    "lint_swift" \
    "Run repository-managed SwiftLint" \
    bash "$repository_root/ci_scripts/tasks/lint_swift.sh"
fi

if $needs_package_build; then
  run_step \
    "build_app" \
    "Build MHPlatform package and example app" \
    bash "$repository_root/ci_scripts/tasks/build_app.sh"

  check_log_for_local_warnings \
    "Check local compiler warnings in build log" \
    "$LAST_LOG_PATH" \
    "build_app_local_warnings"
fi

if $needs_consumer_fixtures; then
  run_step \
    "test_consumer_fixtures" \
    "Build consumer fixtures" \
    bash "$repository_root/ci_scripts/tasks/test_consumer_fixtures.sh"

  check_log_for_local_warnings \
    "Check local compiler warnings in consumer fixture log" \
    "$LAST_LOG_PATH" \
    "consumer_fixture_local_warnings"
fi

if $needs_package_tests; then
  run_step \
    "test_shared_library" \
    "Run Swift package tests" \
    bash "$repository_root/ci_scripts/tasks/test_shared_library.sh"

  check_log_for_local_warnings \
    "Check local compiler warnings in test log" \
    "$LAST_LOG_PATH" \
    "test_shared_library_local_warnings"
fi

if $needs_validator_tests; then
  run_step \
    "test_remote_config_validator" \
    "Test the remote configuration publisher validator" \
    bash "$repository_root/ci_scripts/tasks/test_remote_config_validator.sh"
fi
