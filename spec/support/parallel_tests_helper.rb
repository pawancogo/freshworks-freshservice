# frozen_string_literal: true

# Parallel Tests Helper
#
# Provides configuration and helpers for running RSpec tests in parallel
# using the parallel_tests gem. Ensures proper isolation between parallel
# worker processes for shared resources like Redis, file uploads, and caches.
#
# This file is automatically loaded by spec_helper.rb (via spec/support/*.rb).
# Detect parallel mode using: ParallelTestsHelper.parallel_mode?

module ParallelTestsHelper
  extend self

  # Check if tests are running in parallel mode.
  # parallel_tests sets TEST_ENV_NUMBER for worker processes (empty for worker 0, "2" for worker 1, etc.)
  # @return [Boolean] true if running under parallel_tests
  def parallel_mode?
    ENV.key?('TEST_ENV_NUMBER') || ENV['PARALLEL_TEST_GROUPS'].present?
  end

  # Get the current worker process number (1-indexed).
  # @return [Integer] process number: 1 for primary worker, 2+ for additional workers
  def process_number
    env_number = ENV['TEST_ENV_NUMBER'].to_s
    env_number.empty? ? 1 : env_number.to_i
  end

  # Get a unique identifier string for the current parallel process.
  # @return [String] e.g. "process_1", "process_2"
  def process_identifier
    "process_#{process_number}"
  end

  # Generate a process-specific file path to avoid write conflicts between workers.
  # @param base_path [String] the original file path
  # @return [String] path with process number inserted before extension
  def process_specific_path(base_path)
    return base_path unless parallel_mode?

    dir = File.dirname(base_path)
    ext = File.extname(base_path)
    name = File.basename(base_path, ext)

    File.join(dir, "#{name}_#{process_identifier}#{ext}")
  end

  # Get a process-specific temp directory.
  # @return [String] path to process-specific temp directory
  def temp_directory
    dir = Rails.root.join('tmp', 'parallel', process_identifier)
    FileUtils.mkdir_p(dir) unless File.exist?(dir)
    dir.to_s
  end

  # Clean up process-specific resources after the test suite completes.
  def cleanup!
    return unless parallel_mode?

    # Clean up temp directory
    temp_dir = Rails.root.join('tmp', 'parallel', process_identifier)
    FileUtils.rm_rf(temp_dir) if File.exist?(temp_dir)

    # Flush this worker's Redis DB
    flush_redis!
  end

  # Flush all Redis connections for the current process.
  # Each parallel worker uses a different Redis DB (set via TEST_ENV_NUMBER in redis.yml),
  # so FLUSHDB only affects this worker's data.
  def flush_redis!
    [$redis_tickets_conn, $redis_reports_conn, $redis_integrations_conn,
     $redis_portal_conn, $redis_others_conn, $timemachine_redis_conn].each do |conn|
      conn&.flushdb
    rescue StandardError => e
      Rails.logger.warn "ParallelTestsHelper: Failed to flush Redis connection: #{e.message}"
    end
  end

  # Log a message with process identifier prefix.
  # @param message [String] the message to log
  def log(message)
    prefix = parallel_mode? ? "[#{process_identifier}] " : ''
    puts "#{prefix}#{message}"
  end
end

# RSpec hooks for parallel test isolation
RSpec.configure do |config|
  config.before(:suite) do
    if ParallelTestsHelper.parallel_mode?
      ParallelTestsHelper.log "Starting parallel test worker #{ParallelTestsHelper.process_number}"
      ParallelTestsHelper.log "Database: #{ActiveRecord::Base.connection_db_config.database}"
    end
  end

  config.after(:suite) do
    if ParallelTestsHelper.parallel_mode?
      ParallelTestsHelper.cleanup!
      ParallelTestsHelper.log "Completed parallel test worker #{ParallelTestsHelper.process_number}"
    end
  end
end

# Configure SimpleCov for parallel tests — each worker writes to its own coverage
# directory to avoid NFS flock race conditions on the shared .resultset.json.
# A post-run collation step merges per-worker results into tmp/coverage/.resultset.json.
if defined?(SimpleCov) && ParallelTestsHelper.parallel_mode?
  SimpleCov.command_name "RSpec-#{ParallelTestsHelper.process_number}"
  SimpleCov.coverage_dir "tmp/coverage_worker_#{ParallelTestsHelper.process_number}"
end

# Configure Capybara with unique server ports per worker to avoid port conflicts
Capybara.server_port = 9887 + ParallelTestsHelper.process_number if defined?(Capybara) && ParallelTestsHelper.parallel_mode?
