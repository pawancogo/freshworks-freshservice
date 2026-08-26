# frozen_string_literal: true

# This helper configures RSpec report output for parallel test execution.
# It's required via .rspec_parallel and sets up JSON and JUnit formatters
# with TEST_ENV_NUMBER in the filename to avoid conflicts between processes.
#
# When RSPEC_SPLIT_REPORT_PREFIX is set (e.g. by parallel_split_test runs), reports
# are written under that prefix (e.g. reports/split_items_controller/json) so split
# runs don't overwrite the main parallel_rspec reports (reports/json, reports/junit).

if ENV['TEST_ENV_NUMBER']
  test_env_number = ENV['TEST_ENV_NUMBER']
  report_base = ENV['RSPEC_SPLIT_REPORT_PREFIX'].presence || 'reports'
  # Use 'json' and 'junit' so Jenkins merge finds reports under reports/json/ or reports/split_*/json/
  json_dir = File.join(report_base, 'json')
  junit_dir = File.join(report_base, 'junit')

  require 'fileutils'
  FileUtils.mkdir_p(json_dir)
  FileUtils.mkdir_p(junit_dir)

  RSpec.configure do |config|
    config.add_formatter('json', File.join(json_dir, "report#{test_env_number}.json"))

    begin
      require 'rspec_junit_formatter'
      config.add_formatter(RspecJunitFormatter, File.join(junit_dir, "report#{test_env_number}.xml"))
    rescue LoadError
      # RspecJunitFormatter not available, skip JUnit output
    end
  end
end
