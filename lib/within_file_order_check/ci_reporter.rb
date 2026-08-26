#!/usr/bin/env ruby
# frozen_string_literal: true

require 'json'
require_relative 'main'
require_relative 'ci_reporter_module'

module WithinFileOrderCheck
  module CiReporter
    # Empty module to satisfy Zeitwerk autoloader
  end
end

if __FILE__ == $0
  config_file = ARGV[0]
  config = JSON.parse(File.read(config_file))

  node_files = config["nodeResultFiles"]
  backlog_file = "backlog.json"

  # 1. Merge node results
  merged_results = {}
  node_files.each do |nf|
    next unless File.exist?(nf)
    data = JSON.parse(File.read(nf))
    merged_results.merge!(data)
  end

  # 2. Load backlog
  backlog_data = JSON.parse(File.read(backlog_file)) rescue {}
  failed_in_all = backlog_data.dig("failed_in_all_builds", "examples") || []
  random_failures = backlog_data.dig("random_failures", "examples") || []
  backlog_examples = failed_in_all + random_failures

  # 3. Convert to WithinFileOrderCheck::Result structs
  results = []
  merged_results.each do |spec_path, file_data|
    runs = file_data["runs"] || {}

    defined_status = :pass
    random_results = []
    examples_map = {}

    runs.each do |run_key, run_data|
      status = (run_data["status"] == 0) ? :pass : :fail

      if run_key.include?("defined_order")
        defined_status = status
      else
        seed_match = run_key.match(/random_(\d+)/)
        seed = seed_match ? seed_match[1].to_i : 0
        random_results << { seed: seed, status: status }
      end

      # Process examples
      (run_data["examples"] || []).each do |ex|
        id = ex["id"]
        short_id = id[/(\[[\d:]+\])$/, 1] || id

        examples_map[short_id] ||= {
          id: short_id,
          description: ex["description"],
          defined_status: :passed,
          random_statuses: [],
          classification: :clean
        }

        ex_status = (ex["status"] == "passed") ? :passed : :failed

        if run_key.include?("defined_order")
          examples_map[short_id][:defined_status] = ex_status
        else
          seed_match = run_key.match(/random_(\d+)/)
          seed = seed_match ? seed_match[1].to_i : 0
          examples_map[short_id][:random_statuses] << { seed: seed, status: ex_status }
        end
      end
    end

    # Classify examples
    examples = examples_map.values.map do |ex_data|
      ex_result = WithinFileOrderCheck::ExampleResult.new(**ex_data)
      ex_result.classification = WithinFileOrderCheck::Runner.classify_example(ex_result)
      ex_result
    end

    # Classify file
    classification = if defined_status == :fail
      :broken
    else
      WithinFileOrderCheck::Runner.classify(random_results)
    end

    results << WithinFileOrderCheck::Result.new(
      file: spec_path,
      defined_status: defined_status,
      random_results: random_results,
      classification: classification,
      examples: examples
    )
  end

  # 4. Call CIReporter
  WithinFileOrderCheck::CIReporter.write_artifacts_with_backlog(
    results,
    output_dir: ".",
    random_runs: 0, # Not strictly needed for the output since we use actual random_results size
    backlog: backlog_examples,
    title: config["title"],
    branch: config["branch"],
    meta: config["meta"]
  )
end
