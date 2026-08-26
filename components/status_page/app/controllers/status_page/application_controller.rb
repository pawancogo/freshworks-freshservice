# frozen_string_literal: true

module StatusPage
  class ApplicationController < ApiApplicationController
    include StatusPage::Engine.routes.url_helpers
    include StatusPage::ErrorHandler

    before_action :check_workspace_feature, :check_status_page_config

    private

    # We use this method to construct link header when response is paginated
    # Since we don't have any case where pagination is required, we are commenting this method
    # def engine_url_for
    #   status_page_engine.url_for(only_path: false)
    # end

    def feature_name
      :status_page
    end

    def check_workspace_feature
      render_base_error(:require_workspace_feature, 403, feature: feature_name) unless available_in_workspace?
    end

    def check_status_page_config
      render_base_error(:status_page_not_found, 404) unless status_page_config && current_status_page
    end

    def status_page_config_hash
      status_page_config&.config
    end

    def status_page_host
      current_status_page[:domain]
    end

    def current_status_page
      @current_status_page ||= status_page_config_hash[:status_pages].detect { |hsh| hsh[:id] == params[:status_page_id].to_i }
    end

    def status_page_config
      @status_page_config ||= Config.status_page(current_context)
    end

    # For ESM accounts, returns true only for IT workspaces (excluding global workspace) when feature is enabled
    # For non-ESM accounts, returns true if feature enabled
    def available_in_workspace?
      current_context.non_global_it_like_template?
    end

    def render_data_with_location(data, status: :ok, location:)
      @response_data = data
      render '/response', status: status, location: location
    end

    def add_link_header(meta)
      super({ page: meta['next'] }) if meta['next'].present?
    end
  end
end
