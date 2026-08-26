# frozen_string_literal: true

require_relative '../../../spec/spec_helper'
Dir[Rails.root.join('components/service_bot/spec/helpers/**/*.rb')].each do |file|
  require file
end

RSpec.configure do |config|
  # config.include MyTestHelper

  # ChannelUser can return a String when stubs leak across examples; default avoids UserInfo#build_response errors.
  config.before(:each) do
    allow_any_instance_of(ServiceBot::Slack::UserInfo).to receive(:call).and_return({})
  end

  config.before(:all) do
    @routes = ServiceBot::Engine.routes
  end

  config.after(:all) do
    @routes = Rails.application.routes
  end
end
