# frozen_string_literal: true

module Policy
  class ApplicationController < ApiApplicationController
    private

    def engine_url_for
      policy_engine.url_for(only_path: false)
    end
  end
end
