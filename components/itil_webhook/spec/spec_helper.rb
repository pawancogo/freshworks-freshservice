# frozen_string_literal: true

require_relative '../../../spec/spec_helper'
require_relative 'helpers/webhooks_spec_helper'

RSpec.configure do |config|

  config.before(:all) do
    @routes = ItilWebhook::Engine.routes
  end

  config.after(:all) do
    @routes = Rails.application.routes
  end
end
