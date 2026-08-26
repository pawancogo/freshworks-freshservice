# frozen_string_literal: true

require_relative '../../../spec/spec_helper'
Dir[Rails.root.join('components/offboarding/spec/helpers/offboarding/*.rb').to_s].each { |file| require file }
require_relative './api_v2_helper'

RSpec.configure do |config|

  # config.include MyTestHelper
  config.include Offboarding::ApiV2Helper

  config.before(:all) do
    @routes = Offboarding::Engine.routes
  end

  config.after(:all) do
    @routes = Rails.application.routes
  end
end
