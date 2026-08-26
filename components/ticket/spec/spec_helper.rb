# frozen_string_literal: true

require_relative '../../../spec/spec_helper'
Dir[Rails.root.join('components/ticket/spec/helpers/**/*.rb')].each { |file| require file unless file.end_with?('_spec.rb') }
RSpec.configure do |config|
  # config.include MyTestHelper

  config.before(:all) do
    @routes = Ticket::Engine.routes
  end

  config.after(:all) do
    @routes = Rails.application.routes
  end
end
