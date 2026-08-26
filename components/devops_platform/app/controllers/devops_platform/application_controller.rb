# frozen_string_literal: true

module DevopsPlatform
  class ApplicationController < ApiApplicationController
    private

    def engine_url_for
      devops_platform_engine.url_for(only_path: false)
    end
  end
end
