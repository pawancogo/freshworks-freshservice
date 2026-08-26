# frozen_string_literal: true

require_relative '../../../spec/spec_helper'
require Rails.root.join('components/cmdb/spec/helpers/cmdb/redis_clear_helper')
Dir[Rails.root.join('components/contract/spec/helpers/**/*.rb')].each { |file| require file }

RSpec.configure do |config|
  # config.include MyTestHelper

  config.before(:all) do
    @routes = Contract::Engine.routes
  end

  config.after(:all) do
    @routes = Rails.application.routes
  end
end
