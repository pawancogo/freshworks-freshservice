# frozen_string_literal: true

require_relative '../../../spec/spec_helper'
Dir["#{Rails.root}/components/cmdb/spec/helpers/**/*.rb"].each { |file| require file }

RSpec.configure do |config|
  # config.include MyTestHelper

  config.before(:all) do
    @routes = Cmdb::Engine.routes
  end

  config.after(:all) do
    @routes = Rails.application.routes
  end
end
