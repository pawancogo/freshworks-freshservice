# frozen_string_literal: true

require_relative '../../../spec/spec_helper'
Dir[Rails.root.join('components/solution/spec/helpers/**/*.rb')].each { |file| require file }

RSpec.configure do |config|
  # config.include MyTestHelper
  config.include Solution::BaseHelper

  config.before(:all) do
    @routes = Solution::Engine.routes
  end

  config.after(:all) do
    @routes = Rails.application.routes
  end
end
