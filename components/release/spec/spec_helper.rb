# frozen_string_literal: true

require_relative '../../../spec/spec_helper'
Dir[Rails.root.join('components/dashboard/spec/helpers/**/*.rb')].each { |file| require file }
Dir[Rails.root.join('components/release/spec/helpers/**/*.rb')].each { |file| require file }

RSpec.configure do |config|
  # config.include MyTestHelper

  config.before(:all) do
    @routes = Release::Engine.routes
  end

  config.after(:all) do
    @routes = Rails.application.routes
  end
end
