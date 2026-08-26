# frozen_string_literal: true
require_relative '../../../spec/support/api_v2_helper'

module Offboarding
  module ApiV2Helper
    include ::ApiV2Helper

    def initial_setup
      setup
      @routes = Offboarding::Engine.routes
    end

    def teardown
      @routes = Rails.application.routes
    end
  end
end
