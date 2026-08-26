# frozen_string_literal: true

require_relative '../../../spec/spec_helper'

RSpec.configure do |config|
  # config.include MyTestHelper

  config.before(:all) do
    @routes = DocumentGenerator::Engine.routes
  end

  config.after(:all) do
    @routes = Rails.application.routes
  end
end
