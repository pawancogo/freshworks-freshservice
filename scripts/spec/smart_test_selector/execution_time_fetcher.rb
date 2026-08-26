# frozen_string_literal: true

require 'json'
require 'fileutils'
require 'active_support/core_ext/object/blank'
require_relative 'constants'
require_relative 'file_handler'

module SmartTestSelector
  # ExecutionTimeFetcher - Downloads spec execution time data from S3
  #
  # This fetches the execution_time_report JSON from S3, trying the specified
  # branch first, then falling back to prestaging if not found.
  #
  # Supports pre-downloaded files via EXECUTION_TIME_REPORT_PATH env variable.
  # The Jenkins pipeline (downloadExecutionTimeReportAndStash) already downloads
  # the report before running the optimizer, so this avoids a duplicate S3 call.
  #
  # Usage:
  #   fetcher = ExecutionTimeFetcher.new(branch: 'my-branch')
  #   timing_data = fetcher.execute
  #   # Returns: { "spec/file_spec.rb" => 45.2, ... }
  class ExecutionTimeFetcher
    include SmartTestSelector::Helpers::FileHandler
    include SmartTestSelector::Constants

    TEMP_FILE = 'tmp/execution_time_report.json'

    def initialize(branch: nil)
      @branch = branch || FALLBACK_BRANCH
    end

    def execute
      puts '=' * 60
      puts 'ExecutionTimeFetcher: Loading timing data'
      puts '=' * 60
      puts "  Branch: #{@branch}"
      puts "  Fallback: #{FALLBACK_BRANCH}"
      puts

      # Check for pre-downloaded file first (set by Jenkins pipeline)
      timing_data = load_pre_downloaded_report

      # If no pre-downloaded file, download from S3
      if timing_data.nil?
        timing_data = download_timing_data(@branch)

        # Fall back to prestaging if branch-specific data not found
        if timing_data.nil? && @branch != FALLBACK_BRANCH
          puts "  Branch data not found, trying fallback: #{FALLBACK_BRANCH}"
          timing_data = download_timing_data(FALLBACK_BRANCH)
        end
      end

      if timing_data.nil?
        puts '  WARNING: No timing data found from pre-downloaded file or S3'
        puts "  Will use default time (#{DEFAULT_SPEC_TIME_SECONDS}s) for all specs"
        return {}
      end

      puts "  Loaded timing data for #{timing_data.size} specs"
      timing_data
    end

    # Get execution time for a specific spec, with default fallback
    def self.get_time(timing_data, spec_path, default: DEFAULT_SPEC_TIME_SECONDS)
      normalized = spec_path.sub(%r{^\./}, '')
      timing_data[normalized] || timing_data["./#{normalized}"] || default
    end

    private

    # Load from a pre-downloaded file if EXECUTION_TIME_REPORT_PATH is set
    # or if the standard Jenkins workspace path exists.
    # The Jenkins pipeline downloads this via downloadExecutionTimeReportAndStash()
    # before calling autoAssignNewSpecs().
    def load_pre_downloaded_report
      local_path = ENV['EXECUTION_TIME_REPORT_PATH']

      # Also check the standard Jenkins workspace location
      if local_path.blank?
        workspace = ENV['WORKSPACE']
        if workspace
          candidate = File.join(workspace, 's3_execution_time_report.json')
          local_path = candidate if File.exist?(candidate)
        end
      end

      return nil if local_path.blank?

      unless File.exist?(local_path)
        puts "  Pre-downloaded file not found: #{local_path}"
        return nil
      end

      puts "  Using pre-downloaded report: #{local_path}"
      begin
        data = JSON.parse(File.read(local_path))
        puts "  Loaded #{data.size} entries from pre-downloaded file"
        data
      rescue JSON::ParserError => e
        puts "  ERROR: Failed to parse pre-downloaded JSON: #{e.message}"
        nil
      end
    end

    def download_timing_data(branch)
      s3_path = "s3://#{S3_BUCKET}/#{S3_EXECUTION_TIME_PATH}/execution_time_report_#{branch}.json"
      local_path = TEMP_FILE

      # Ensure temp directory exists
      FileUtils.mkdir_p(File.dirname(local_path))

      # Download from S3
      puts "  Downloading: #{s3_path}"
      result = system("aws s3 cp #{s3_path} #{local_path} 2>/dev/null")

      unless result && File.exist?(local_path)
        puts "  File not found: #{s3_path}"
        return nil
      end

      # Parse JSON
      begin
        data = JSON.parse(File.read(local_path))
        puts "  Downloaded successfully: #{data.size} entries"
        data
      rescue JSON::ParserError => e
        puts "  ERROR: Failed to parse JSON: #{e.message}"
        nil
      ensure
        # Clean up temp file
        FileUtils.rm_f(local_path)
      end
    end
  end
end
