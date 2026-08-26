# frozen_string_literal: true

# SimpleCov Setup Module
# Provides conditional SimpleCov configuration for API-focused test environments
module SimpleCovSetup
  # Setup SimpleCov with conditional loading for API tests
  require_relative '../../lib/simple_cov_helper'
  SimpleCovHelper.setup(:api, skip_message: 'SimpleCov is disabled via DISABLE_SIMPLECOV=true. Skipping API coverage setup.')

  # SimpleCov does not show files with 0% coverage that are not eagerloaded.
  # Hence including them (commented out as in original).
  # all_files = Dir['api/lib/*.rb'] + Dir['api/app/delegators/*.rb']
  # base_result = {}
  # all_files.each do |file|
  #   absolute = File::expand_path(file)
  #   lines = File.readlines(absolute, :encoding => 'UTF-8')
  #   base_result[absolute] = lines.map do |l|
  #     l.strip!
  #     l.empty? || l =~ /^end$/ || l[0] == '#' ? nil : 0
  #   end
  # end

  # SimpleCov.at_exit do
  #   merged = SimpleCov.result.original_result.merge_resultset(base_result)
  #   result = SimpleCov::Result.new(merged)
  #   result.command_name = SimpleCov.result.command_name
  #   result.format!
  # end
end
