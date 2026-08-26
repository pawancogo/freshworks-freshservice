#!/usr/bin/env ruby
# frozen_string_literal: true

require 'json'
require 'fileutils'
require 'optparse'
require 'rexml/document'

module Runway
  class MergeParallelRspecArtifacts
    SUMMARY_KEYS = %w[example_count failure_count pending_count errors_outside_of_examples_count].freeze
    SYNTHETIC_REPORT = {
      'version' => 'synthetic',
      'examples' => [],
      'summary' => {
        'example_count' => 0,
        'failure_count' => 0,
        'pending_count' => 0,
        'errors_outside_of_examples_count' => 0
      },
      'summary_line' => '0 examples, 0 failures (MERGE FAILED: no worker reports could be parsed)'
    }.freeze

    def initialize(expected_workers:, coverage_degraded_path:, duplicate_examples_path:)
      @expected_workers = expected_workers
      @coverage_degraded_path = coverage_degraded_path
      @duplicate_examples_path = duplicate_examples_path
    end

    def run
      collate_coverage
      merge_json_reports
      merge_junit_reports
      exit duplicate_examples? ? 1 : 0
    end

    private

    attr_reader :expected_workers, :coverage_degraded_path, :duplicate_examples_path

    def collate_coverage
      coverage_files = Dir.glob('tmp/coverage_worker_*/.resultset.json').sort
      warn "=== COVERAGE STATUS: Found #{coverage_files.size} out of #{expected_workers} expected coverage files ==="

      merged, parse_errors = merge_coverage_files(coverage_files)
      degraded_reasons = coverage_degraded_reasons(coverage_files.size, parse_errors, merged)
      return write_degraded_coverage(degraded_reasons) if degraded_reasons.any?

      write_collated_coverage(merged)
    end

    def merge_coverage_files(coverage_files)
      merged = {}
      parse_errors = 0
      index = 0

      while index < coverage_files.length
        file = coverage_files[index]
        begin
          merge_coverage_file(file, index, merged)
        rescue StandardError => e
          parse_errors += 1
          warn "  WARNING: Failed to parse #{file}: #{e.class}: #{e.message}"
        end
        index += 1
      end

      [merged, parse_errors]
    end

    def merge_coverage_file(file, index, merged)
      warn "  Merging coverage from #{file}"
      JSON.parse(read_utf8(file)).each do |command_name, payload|
        merged["#{command_name} Worker #{index}"] = payload
      end
    end

    def coverage_degraded_reasons(found_files_count, parse_errors, merged)
      reasons = []
      reasons << "expected #{expected_workers} coverage files, found #{found_files_count}" if found_files_count < expected_workers
      reasons << "#{parse_errors} coverage file(s) could not be parsed" if parse_errors.positive?
      reasons << 'no mergeable worker coverage resultsets were found' if merged.empty?
      reasons
    end

    def write_degraded_coverage(degraded_reasons)
      File.write(coverage_degraded_path, degraded_reasons.join("\n") + "\n")
      warn "  Degraded coverage detected: #{degraded_reasons.join(' | ')}"
    end

    def write_collated_coverage(merged)
      FileUtils.mkdir_p('tmp/coverage')
      File.write('tmp/coverage/.resultset.json', JSON.generate(merged))
      warn "  Merged #{merged.size} command(s) into tmp/coverage/.resultset.json"
    end

    def merge_json_reports
      report_files = Dir.glob('reports/json/report*.json').sort
      warn_json_merge_start(report_files)

      merged_report, valid_count = build_merged_json_report(report_files)
      warn_worker_status(valid_count)

      merged_report ||= synthetic_report
      detect_duplicate_examples!(merged_report)
      write_json_report(merged_report)
    end

    def warn_json_merge_start(report_files)
      warn '=== DEBUG MERGE: Starting JSON report merge ==='
      warn "=== DEBUG MERGE: Expected parallel workers: #{expected_workers} ==="
      warn "=== DEBUG MERGE: Glob found #{report_files.size} files: #{report_files.inspect} ==="
    end

    def build_merged_json_report(report_files)
      valid_count = 0
      merged_report = nil

      report_files.each do |file|
        data = read_json_report(file)
        next unless data

        valid_count += 1
        merged_report = merge_report_data(merged_report, data)
      end

      [merged_report, valid_count]
    end

    def read_json_report(file)
      size = File.size(file)
      warn "=== DEBUG MERGE: Processing #{file} (#{size} bytes) ==="
      return warn_empty_json_report(file) if size.zero?

      data = JSON.parse(read_utf8(file))
      warn_json_report_details(file, data)
      data
    rescue StandardError => e
      warn "=== DEBUG MERGE: PARSE ERROR for #{file}: #{e.class}: #{e.message} ==="
      nil
    end

    def warn_empty_json_report(file)
      warn "=== DEBUG MERGE: SKIP (0-byte) #{file} - worker may have died before writing ==="
      nil
    end

    def warn_json_report_details(file, data)
      warn "=== DEBUG MERGE: Parsed OK. Keys: #{data.keys.inspect} ==="
      if data.key?('summary')
        warn "=== DEBUG MERGE: summary=#{data['summary'].inspect} ==="
      else
        warn "=== DEBUG MERGE: WARNING - no summary key in #{file} ==="
      end
    end

    def warn_worker_status(valid_count)
      warn "=== WORKER STATUS: #{valid_count} out of #{expected_workers} workers produced valid reports ==="
      if valid_count < expected_workers
        warn "=== WORKER STATUS: WARNING - #{expected_workers - valid_count} worker(s) may have died or produced empty/corrupt reports ==="
      elsif valid_count == expected_workers
        warn "=== WORKER STATUS: SUCCESS - All #{expected_workers} workers completed successfully ==="
      else
        warn '=== WORKER STATUS: UNEXPECTED - More valid reports than expected workers! ==='
      end
    end

    def write_json_report(merged_report)
      FileUtils.mkdir_p('reports/json')
      File.write('reports/json/report.json', JSON.generate(merged_report))
      warn "=== DEBUG MERGE: Wrote reports/json/report.json (#{File.size('reports/json/report.json')} bytes) ==="
    end

    def merge_junit_reports
      files = Dir.glob('reports/junit/report*.xml').sort
      warn "=== DEBUG XML MERGE: Found #{files.size} XML files: #{files.inspect} ==="
      warn "=== XML WORKER STATUS: #{files.size} out of #{expected_workers} workers produced XML reports ==="

      merged_suites = REXML::Element.new('testsuites')
      files.each do |file|
        merge_junit_file(file, merged_suites)
      end

      FileUtils.mkdir_p('reports/junit')
      File.write('reports/junit/report.xml', merged_suites.to_s)
      warn "=== DEBUG XML MERGE: Wrote reports/junit/report.xml (#{File.size('reports/junit/report.xml')} bytes) ==="
    end

    def merge_junit_file(file, merged_suites)
      warn "=== DEBUG XML MERGE: Processing #{file} (#{File.size(file)} bytes) ==="
      doc = REXML::Document.new(read_utf8(file))
      doc.root&.elements&.each { |element| merged_suites.add_element(element) }
    rescue StandardError => e
      warn "=== DEBUG XML MERGE: ERROR for #{file}: #{e.class}: #{e.message} ==="
    end

    def merge_report_data(merged_report, data)
      return normalize_report(data) unless merged_report

      merged_report['examples'] = merge_array_values(merged_report, data, 'examples')
      merge_summary!(merged_report, data)
      merge_messages!(merged_report, data)
      merged_report['summary_line'] = summary_line_for(merged_report['summary'])
      merged_report
    end

    def normalize_report(data)
      report = data.dup
      report['examples'] = Array(report['examples'])
      report['summary'] = (report['summary'] || {}).dup
      report['summary_line'] ||= summary_line_for(report['summary'])
      report
    end

    def merge_summary!(merged_report, data)
      merged_summary = merged_report['summary'] ||= {}
      data_summary = data.fetch('summary', {})
      SUMMARY_KEYS.each do |key|
        merged_summary[key] = merged_summary.fetch(key, 0).to_i + data_summary.fetch(key, 0).to_i
      end
    end

    def merge_messages!(merged_report, data)
      return unless merged_report.key?('messages') || data.key?('messages')

      merged_report['messages'] = merge_array_values(merged_report, data, 'messages').uniq
    end

    def merge_array_values(left, right, key)
      Array(left[key]) + Array(right[key])
    end

    def synthetic_report
      JSON.parse(JSON.generate(SYNTHETIC_REPORT))
    end

    def detect_duplicate_examples!(merged_report)
      duplicate_counts = Array(merged_report['examples'])
        .filter_map { |example| example['id'] if example.is_a?(Hash) && example['id'] }
        .tally
        .select { |_id, count| count > 1 }

      return if duplicate_counts.empty?

      lines = duplicate_counts.sort_by { |example_id, count| [-count, example_id] }
        .map { |example_id, count| "#{count}x #{example_id}" }

      File.write(duplicate_examples_path, lines.join("\n") + "\n")
      warn "=== DEBUG MERGE: Duplicate example IDs detected (#{duplicate_counts.size}) ==="
    end

    def duplicate_examples?
      File.exist?(duplicate_examples_path) && !File.zero?(duplicate_examples_path)
    end

    def summary_line_for(summary)
      examples = summary.fetch('example_count', 0).to_i
      failures = summary.fetch('failure_count', 0).to_i
      pending = summary.fetch('pending_count', 0).to_i
      outside = summary.fetch('errors_outside_of_examples_count', 0).to_i
      "#{examples} examples, #{failures} failures, #{pending} pending, #{outside} error(s) outside examples"
    end

    def read_utf8(path)
      File.read(path).encode('UTF-8', invalid: :replace, undef: :replace, replace: '?')
    end
  end
end

options = {
  expected_workers: 0,
  coverage_degraded_path: 'coverage_degraded.txt',
  duplicate_examples_path: 'duplicate_example_ids.txt'
}

OptionParser.new do |parser|
  parser.on('--expected-workers N', Integer) { |value| options[:expected_workers] = value }
  parser.on('--coverage-degraded-path PATH') { |value| options[:coverage_degraded_path] = value }
  parser.on('--duplicate-examples-path PATH') { |value| options[:duplicate_examples_path] = value }
end.parse!

Runway::MergeParallelRspecArtifacts.new(**options).run
