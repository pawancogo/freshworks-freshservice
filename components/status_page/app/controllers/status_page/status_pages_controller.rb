# frozen_string_literal: true

require_relative './application_controller'

module StatusPage
  class StatusPagesController < ApplicationController
    skip_before_action :build_object, only: :create
    skip_before_action :check_status_page_config

    def create
      response = CreateStatusPageService.new(current_context, status_page_params).perform
      render_data(response, status: :created)
    end

    # Skipping check_status_page_config here since we need an empty array when there are no status pages
    def index
      render_data(status_pages)
    end

    private

    def status_pages
      {
        status_pages: status_page_config_hash ? status_page_config_hash[:status_pages] : []
      }
    end

    def status_page_params
      @status_page_params ||=
        params.require(:status_page).permit(:name, :domain, :active, :private, account: {}, settings: {})
    end

    def validate_params
      status_page_validation = StatusPageValidation.new(status_page_params, nil, true)
      render_errors(status_page_validation.errors, status_page_validation.error_options) unless status_page_validation.valid?(action)
    end

    def validate_filter_params
      super(%w(workspace_id))
    end

    def admin_module
      true
    end
  end
end
