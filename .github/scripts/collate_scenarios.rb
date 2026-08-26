#!/usr/bin/env ruby
# frozen_string_literal: true
#
# Builds a single LLM user prompt from impacted automation outputs (pr_results + FR map + AST).
# Used by .github/workflows/impacted_automation_test_case.yml (CloudVerse step).
#
# Usage (from repo root, after Package step):
#   ruby .github/scripts/collate_scenarios.rb > impacted_outputs/collated_impact_prompt.txt
#
# Optional args override default paths under impacted_outputs/:
#   ruby .github/scripts/collate_scenarios.rb [pr_results.json] [test_case_imp_summary.json] [pr_method_changes.json]
#
# Env:
#   COLLATED_PROMPT_OUT — if set, also writes the same text to this path (in addition to stdout).
#   COLLATE_MAX_PROMPT_BYTES — hard cap on the final assembled prompt (default 350_000). CloudVerse / chat APIs
#     often reject oversized JSON bodies with HTTP 400; per-section limits alone can still exceed request limits.

MAX_AST_BYTES = 100_000
# Cap huge JSON inputs so collate + CloudVerse stay fast (Package step writes full files to artifacts).
MAX_PR_RESULTS_BYTES = 512_000
MAX_FR_MAP_BYTES = 512_000
def env_positive_int(name, default)
  v = ENV[name].to_s.strip
  return default if v.empty?

  n = Integer(v)
  n.positive? ? n : default
rescue ArgumentError
  default
end

MAX_TOTAL_PROMPT_BYTES = env_positive_int('COLLATE_MAX_PROMPT_BYTES', 350_000)

# Core instructions for the impact / scenario collation prompt.
PROMPT_INSTRUCTIONS = <<~PROMPT.strip
  You summarize and collate impacted automation test scenarios for a pull request.

  You will receive structured inputs below:

  1. **pr_results.json** — Impact selection output: changed files and Ruby methods mapped to impacted test case IDs. When present, each case may include FreshRelease fields (title, module, first_level_submodule, second_level_submodule) merged from the test run.

  2. **test_case_imp_summary.json** — FreshRelease-oriented map: test case key → title, module, submodules (from the test run API summary script).

  3. **pr_method_changes.json** (optional, may be truncated) — AST-derived method-level changes in the PR.

  **Your tasks**
  - Group or cluster impacted scenarios by module / feature area using titles and module fields.
  - Estimate how many distinct automation scenarios are implicated; note obvious overlap or duplication across files.
  - List 5–10 representative test case titles or TC keys that characterize blast radius.
  - Give a one-line regression risk level (Low / Medium / High) with a short rationale tied to the changed code paths and coverage breadth.

  Use only the data provided; do not invent test cases or modules.
PROMPT

def read_text(path, max_bytes: nil, label: 'file')
  return "(missing file: #{path})\n" if path.to_s.strip.empty? || !File.file?(path)

  raw = File.read(path, encoding: 'UTF-8')
  return raw if max_bytes.nil? || raw.bytesize <= max_bytes

  raw.byteslice(0, max_bytes).force_encoding(Encoding::UTF_8) + "\n... [truncated #{label}]\n"
rescue StandardError => e
  "{\"_read_error\":\"#{e.message}\"}\n"
end

def truncate_ast(text)
  return text if text.bytesize <= MAX_AST_BYTES

  text.byteslice(0, MAX_AST_BYTES).force_encoding(Encoding::UTF_8) + "\n... [truncated]\n"
end

def scrub_utf8(str)
  str.encode(Encoding::UTF_8, invalid: :replace, undef: :replace, replace: '')
end

# Final guard: chat APIs often return HTTP 400 when the JSON body exceeds limits (not always 413).
def truncate_total_prompt(str, max_bytes)
  s = scrub_utf8(str)
  return s if s.bytesize <= max_bytes

  warn "[collate_scenarios] Truncating assembled prompt from #{s.bytesize} to #{max_bytes} bytes (CloudVerse request limit)"
  head = s.byteslice(0, max_bytes)
  head = scrub_utf8(head.force_encoding(Encoding::UTF_8))
  head + "\n... [truncated assembled prompt to #{max_bytes} bytes — set COLLATE_MAX_PROMPT_BYTES to raise]\n"
end

defaults = %w[
  impacted_outputs/pr_results.json
  impacted_outputs/test_case_imp_summary.json
  impacted_outputs/pr_method_changes.json
]

paths = Array.new(3) { |i| ARGV[i].to_s.strip.empty? ? defaults[i] : ARGV[i] }

pr_results = read_text(paths[0], max_bytes: MAX_PR_RESULTS_BYTES, label: 'pr_results.json')
fr_map     = read_text(paths[1], max_bytes: MAX_FR_MAP_BYTES, label: 'test_case_imp_summary.json')
ast_raw    = read_text(paths[2])
ast        = (paths[2] && File.file?(paths[2])) ? truncate_ast(ast_raw) : ast_raw

sections = [
  PROMPT_INSTRUCTIONS,
  '',
  '--- pr_results.json ---',
  pr_results,
  '',
  '--- test_case_imp_summary.json ---',
  fr_map
]

sections += ['', '--- pr_method_changes.json ---', ast] if File.file?(paths[2])

assembled = truncate_total_prompt(sections.join("\n"), MAX_TOTAL_PROMPT_BYTES)
$stdout.write(assembled)

out_path = ENV['COLLATED_PROMPT_OUT'].to_s.strip
File.write(out_path, assembled, encoding: 'UTF-8') unless out_path.empty?
