# frozen_string_literal: true

require 'json_expressions/rspec'
require 'faker'
require_relative '../app/services/application_service'
require_relative '../spec/mock_active_model_errors'
require_relative '../unit/support/worker_helper'

# Setup SimpleCov with conditional loading for unit tests
require_relative '../lib/simple_cov_helper'
SimpleCovHelper.setup(:unit, skip_message: 'SimpleCov is disabled via DISABLE_SIMPLECOV=true. Skipping unit test coverage.')

ROOT = File.expand_path(File.join(File.dirname(__FILE__)) + '/..')

RSpec.configure do |config|
  Kernel.srand config.seed
  Faker::Config.random = Random.new(config.seed)
end
