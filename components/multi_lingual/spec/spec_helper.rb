# frozen_string_literal: true

require_relative '../../../spec/spec_helper'
Dir[Rails.root.join('components/multi_lingual/spec/helpers/**/*.rb')].each { |file| require file }
RSpec.configure do |config|
  # config.include MyTestHelper
  config.include FactoryBot::Syntax::Methods

  config.before(:all) do
    @routes = MultiLingual::Engine.routes
  end

  config.after(:all) do
    @routes = Rails.application.routes
  end
end
