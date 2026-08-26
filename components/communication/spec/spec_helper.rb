# frozen_string_literal: true

require_relative '../../../spec/spec_helper'
Dir[Rails.root.join('components/communication/spec/helpers/**/*.rb')].each { |file| require file }

RSpec.configure do |config|
  config.before(:all) do
    @routes = Communication::Engine.routes
  end

  config.after(:all) do
    @routes = Rails.application.routes
  end
end
