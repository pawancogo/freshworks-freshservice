# frozen_string_literal: true

require_relative '../../../spec/spec_helper'
Dir[Rails.root.join('components/asset/spec/helpers/**/*.rb')].each { |file| require file }
require Rails.root.join('components/cmdb/spec/helpers/cmdb/redis_clear_helper')
require_relative './api_v2_helper'

RSpec.configure do |config|
  # config.include MyTestHelper
  config.include Asset::ApiV2Helper

  config.before(:all) do
    @routes = Asset::Engine.routes
  end

  config.after(:all) do
    @routes = Rails.application.routes
  end
end
