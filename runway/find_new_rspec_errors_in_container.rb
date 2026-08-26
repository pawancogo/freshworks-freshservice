#!/usr/bin/env ruby
# frozen_string_literal: true

require 'json'

module Runway
  class FindNewRspecErrorsInContainer
    REPORT_PATH = 'reports/json/report.json'
    BACKLOG_PATHS = [
      'itildesk_rspec_backlog_failures_v1.json',
      'itildesk_rspec_backlog_failures_v2.json'
    ].freeze

    def run
      report = load_report
      return if report.nil?

      if zero_example_report?(report)
        emit_abort!(abort_message_for(report))
        return
      end

      failures = extract_failures(report)
      backlog_failures = load_backlog_failures
      new_failures = failures.reject { |failure| backlog_failures.include?(failure) }

      File.write('abort_file.txt', 'success')
      File.write('new_errors.txt', write_failures(new_failures))
      File.write('new_errors_with_ids.txt', write_failures(new_failures.map { |failure| failure.split(' ===> ').first }))
    rescue StandardError => e
      emit_abort!("find_new_rspec_errors_in_container failed: #{e.class}: #{e.message}")
    end

    private

    def load_report
      unless File.exist?(REPORT_PATH)
        emit_abort!("RSpec report missing at #{REPORT_PATH}")
        return nil
      end

      raw_report = File.read(REPORT_PATH).to_s.encode('UTF-8', invalid: :replace, undef: :replace, replace: '?').strip
      if raw_report.empty?
        emit_abort!('RSpec report is empty')
        return nil
      end

      JSON.parse(raw_report)
    rescue JSON::ParserError => e
      emit_abort!("RSpec report could not be parsed: #{e.message}")
      return nil
    end

    def load_backlog_failures
      backlog_path = BACKLOG_PATHS.find { |path| File.exist?(path) }
      return [] unless backlog_path

      raw_backlog = normalize_string(File.read(backlog_path)).strip
      return [] if raw_backlog.empty?

      Array(JSON.parse(raw_backlog)).map { |failure| normalize_string(failure).strip }.reject(&:empty?)
    rescue JSON::ParserError
      []
    end

    def zero_example_report?(report)
      report.fetch('summary', {}).fetch('example_count', 0).to_i.zero?
    end

    def abort_message_for(report)
      summary_line = report['summary_line'].to_s.strip
      messages = Array(report['messages']).map { |message| message.to_s.strip }.reject(&:empty?)

      details = if messages.any?
        messages.join(' | ')
      elsif !summary_line.empty?
        summary_line
      else
        'RSpec produced zero examples or an incomplete merged report.'
      end

      "Rspec has failed, please read this log and it could be an environment issue. ===> #{details}"
    end

    def extract_failures(report)
      Array(report['examples']).filter_map do |example|
        next unless example.is_a?(Hash)
        next unless example['status'] == 'failed'

        id = normalize_string(example['id']).strip
        full_description = normalize_string(example['full_description']).strip
        next if id.empty? || full_description.empty?

        "#{id} ===> #{full_description}"
      end
    end

    def emit_abort!(message)
      File.write('abort_file.txt', message)
      File.write('new_errors.txt', "PIPELINE_ERROR: #{message}")
      File.write('new_errors_with_ids.txt', '')
    end

    def write_failures(failures)
      failures = Array(failures).map { |failure| normalize_string(failure).strip }.reject(&:empty?)
      failures.empty? ? 'success' : failures.join("\n")
    end

    def normalize_string(value)
      value.to_s.encode('UTF-8', invalid: :replace, undef: :replace, replace: '?')
    end
  end
end

Runway::FindNewRspecErrorsInContainer.new.run
