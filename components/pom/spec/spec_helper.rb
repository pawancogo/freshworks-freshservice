# frozen_string_literal: true

require_relative '../../../spec/spec_helper'
Dir[Rails.root.join('components/pom/spec/helpers/**/*.rb')].each { |file| require file }

RSpec.configure do |config|
  # config.include MyTestHelper
  config.include PurchaseOrderTestHelper

  config.before(:all) do
    @routes = Pom::Engine.routes
  end

  config.after(:all) do
    @routes = Rails.application.routes
  end
end
