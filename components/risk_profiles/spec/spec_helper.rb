# frozen_string_literal: true

require_relative '../../../spec/spec_helper'
require 'risk_profiles'
Dir[Rails.root.join('components/risk_profiles/spec/helpers/**/*.rb')].each { |file| require file }

SimpleCov.add_group 'RiskProfiles', 'components/risk_profiles' if defined?(SimpleCov) && SimpleCov.running

RSpec.configure do |config|
  config.before(:all) do
    @routes = RiskProfiles::Engine.routes
  end

  config.after(:all) do
    @routes = Rails.application.routes
  end
end
