# frozen_string_literal: true

require_relative '../../../spec/spec_helper'

Dir[Rails.root.join('components/service_catalog/spec/helpers/**/*.rb')].each do |file|
  require file
end

RSpec.configure do |config|
  # config.include MyTestHelper

  config.before(:all) do
    @routes = ServiceCatalog::Engine.routes
  end

  config.after(:all) do
    @routes = Rails.application.routes
  end
end
