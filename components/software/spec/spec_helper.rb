# frozen_string_literal: true

require_relative '../../../spec/spec_helper'
require Rails.root.join('components/cmdb/spec/helpers/cmdb/redis_clear_helper')
Dir[Rails.root.join('components/software/spec/helpers/**/*.rb')].each { |file| require file }
require(Rails.root.join('components/contract/spec/helpers/contract/contracts_test_helper.rb'))

RSpec.configure do |config|
  # config.include MyTestHelper

  config.before(:all) do
    @routes = Software::Engine.routes
  end

  config.after(:all) do
    @routes = Rails.application.routes
  end
end
