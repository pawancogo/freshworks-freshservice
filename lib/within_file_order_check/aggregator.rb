#!/usr/bin/env ruby
# frozen_string_literal: true

require 'json'

module WithinFileOrderCheck
  module Aggregator
    # Empty module to satisfy Zeitwerk autoloader
  end
end

if __FILE__ == $0
  require 'set'
  base = ARGV[0] || "ordercheck_reports"
  results = {}

  Dir.glob(base + "/*/file.txt").each do |ft|
    file_key = File.basename(File.dirname(ft))
    spec_path = File.read(ft).strip
    runs = {}

    # Pass 1: Identify any examples that failed in ANY run
    failed_example_ids = Set.new
    Dir.glob(File.dirname(ft) + "/*/report.json").each do |rj|
      begin
        data = JSON.parse(File.read(rj))
        (data["examples"] || []).each do |e|
          failed_example_ids.add(e["id"]) if e["status"] == "failed"
        end
      rescue StandardError
        # Ignore parse errors in pass 1
      end
    end

    # Pass 2: Build the results, filtering out examples that never failed
    Dir.glob(File.dirname(ft) + "/*/run_status.txt").each do |st|
      run_key = File.basename(File.dirname(st))
      run_dir = File.dirname(st)
      status = File.read(st).strip.to_i
      args = File.exist?("#{run_dir}/rspec_args.txt") ? File.read("#{run_dir}/rspec_args.txt").strip : ""
      cmd = File.exist?("#{run_dir}/min_repro_command.txt") ? File.read("#{run_dir}/min_repro_command.txt").strip : nil
      examples = []
      rj = "#{run_dir}/report.json"
      if File.exist?(rj)
        begin
          data = JSON.parse(File.read(rj))
          examples = (data["examples"] || []).filter_map do |e|
            # Only include this example if it failed in at least one run
            if failed_example_ids.include?(e["id"])
              {id: e["id"], description: e["description"] || e["full_description"], status: e["status"]}
            else
              nil
            end
          end
        rescue StandardError
          nil # skip parse errors
        end
      end
      runs[run_key] = {status: status, rspec_args: args, min_repro_cmd: cmd, examples: examples}
    end
    results[spec_path] = {file_key: file_key, runs: runs}
  end

  File.write(base + "/node_results.json", JSON.pretty_generate(results))
end
