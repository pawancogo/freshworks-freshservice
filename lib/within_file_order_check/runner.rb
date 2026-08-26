#!/usr/bin/env ruby
# frozen_string_literal: true

module WithinFileOrderCheck
  module Runner
    # Empty module to satisfy Zeitwerk autoloader
    # Note: Named RunnerScript because Runner is already defined in main.rb
  end
end

if __FILE__ == $0
  cmd_args = ARGV[0]
  files = ARGV[1]

  # Add type tag so spec_helper_selector loads the correct helper.
  # Patterns aligned with containers_with_specs.yml integration_spec_group and unit_spec_group.
  def normalized_path(path)
    return "" unless path
    path.to_s.sub(%r{^\./+}, "")
  end

  def integration_spec?(path)
    p = normalized_path(path)
    p.start_with?("spec/integration/") || p =~ %r{^components/[^/]+/integration_spec/}
  end

  def unit_spec?(path)
    p = normalized_path(path)
    p.start_with?("unit/") ||
      p =~ %r{^components/[^/]+/unit/} ||
      p.start_with?("spec/api/unit/")
  end

  if integration_spec?(files)
    cmd_args = "--tag type:request " + cmd_args.to_s
  elsif unit_spec?(files)
    cmd_args = "--tag type:unit " + cmd_args.to_s
  end

  report_json_path = ENV['WITHIN_FILE_REPORT_JSON_PATH'].to_s
  report_json_path = "reports/json/report.json" if report_json_path.empty?
  min_repro_path = ENV['WITHIN_FILE_MIN_REPRO_PATH'].to_s
  min_repro_path = "reports/json/min_repro_command.txt" if min_repro_path.empty?

  system("mkdir -p #{File.dirname(report_json_path)}")

  base_cmd = "DISABLE_SIMPLECOV=true bundle exec rspec #{cmd_args} #{files}"
  full_cmd = base_cmd + " --format documentation --format json --out #{report_json_path}"

  warn "-" * 60
  warn "RUNNING: #{full_cmd}"
  warn "-" * 60

  unless system(full_cmd)
    warn "\nFAILURE DETECTED in: #{files}"
    warn "-" * 60

    # Instead of running bisect in CI (which can take minutes per file and
    # caused 3-hour pipeline timeouts when many files fail), we generate
    # the bisect command for the developer to run locally.
    bisect_cmd = base_cmd + " --bisect=verbose"
    File.write(min_repro_path, bisect_cmd + "\n")
    abort
  end

  warn "\nSUCCESS"
end
