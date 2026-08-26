# frozen_string_literal: true
module Journeys
  class PersonalisedColumnsViewsController < ::PersonalisedColumnsViewsController
    include Helpdesk::Utils::LocaleMethods
    skip_before_action :verify_authenticity_token
    before_action :api_set_locale
    before_action :load_personalised_columns, only: [:show, :save]
    before_action :sanitize_view_pref_params, only: [:set_view_preference]
    before_action :require_feature
    before_action :allowed_to_access?

    def set_view_preference
      current_user.journey_request_ui_preference = (@preference)
      current_user.update_columns(preferences: current_user.preferences)
      head :no_content
    end

    private

    def cname
      'journey_request'
    end

    def sanitize_view_pref_params
      @preference = params.delete(:view_preference)&.to_sym
      render_request_error(:bad_request, 400) unless Journeys::ApiJourneysConstants::VIEW_PREFERENCES.include?(@preference)
    end

    def load_personalised_columns
      scope = current_user.safe_send("#{cname}_personalised_columns_view").in_workspace(current_context)
      @personalised_columns_view = scope.where(user_id: current_user.id).first
    end

    def fetch_all_fields
      @header_fields = []
      @selected_columns, @frozen_columns =
        if @personalised_columns_view.present?
          data_set = @personalised_columns_view.data_set
          [data_set['columns'].symbolize_keys!, data_set['frozen_columns']]
        else
          [{}, nil]
        end

      @header_fields.concat(default_table_ui_columns.map(&:deep_dup))
      fetch_position_and_selected if @personalised_columns_view
    end

    def default_table_ui_columns
      Itil::ApiItilConstants::JOURNEY_REQUEST_TABLE_UI_COLUMNS
    end

    def sanitize_columns
      return false if params[:columns].blank?
      fixed_fields = default_table_ui_columns.filter_map { |c| c[:name].to_s if c[:fixed] }
      column_keys = params[:columns].keys
      fixed_fields.each do |required|
        return false unless column_keys.include?(required)
      end
      true
    end

    def personalised_column_view_name
      :journey_request_table_ui_headers
    end

    def render_fields
      render_view(PersonalisedColumnsViewBlueprint, @header_fields, 200, view: personalised_column_view_name, root: :headers)
    end

    def ember_view?
      true
    end

    def allowed_to_access?
      return (current_user&.privilege?(:view_journey_requests) || current_user&.privilege?(:admin_tasks))
    end

    def require_feature
      render_request_error(:require_feature, 403) unless Account.current.features_included?(:journeys)
    end
  end
end
