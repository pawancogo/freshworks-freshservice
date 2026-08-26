# frozen_string_literal: true

module Workload
  class ApplicationController < ApiApplicationController
    before_action :validate_workload_feature

  	private

    def engine_url_for
      workload_engine.url_for(only_path: false)
    end

    def validate_workload_feature
      head :not_found unless Account.current.workload_management_enabled?
    end
  end
end
