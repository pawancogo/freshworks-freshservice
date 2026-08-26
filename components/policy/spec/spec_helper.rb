# frozen_string_literal: true

require_relative '../../../spec/spec_helper'

Dir[Rails.root.join('components/policy/spec/helpers/policy/*.rb')].each do |file|
  require file
end

RSpec.configure do |config|
  config.before(:all) do
    @routes = Policy::Engine.routes
  end

  config.after(:all) do
    @routes = Rails.application.routes
  end
end
