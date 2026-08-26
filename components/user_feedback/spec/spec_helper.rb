# frozen_string_literal: true

require_relative '../../../spec/spec_helper'

RSpec.configure do |config|

  config.before(:all) do
    @routes = UserFeedback::Engine.routes
  end

  config.after(:all) do
    @routes = Rails.application.routes
  end
end
