# frozen_string_literal: true

module WorkflowService
  class ApplicationController < ApiApplicationController
    private

    def engine_url_for
      workflow_service_engine.url_for(only_path: false)
    end
  end
end
