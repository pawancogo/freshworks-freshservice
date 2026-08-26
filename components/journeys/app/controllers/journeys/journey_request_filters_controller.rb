# frozen_string_literal: true
module Journeys
  class JourneyRequestFiltersController < Journeys::ApplicationController
    include Journeys::JourneyRequestFiltersConcern
    include Helpdesk::Utils::LocaleMethods
    around_replica_for(actions: %i[index show])
    before_action :api_set_locale
    before_action :check_v1_access  # Block v1 API when v2 is enabled
    before_action :load_journey_filters, only: :index
    before_action :check_visibility, only: %i[show star unstar]
    before_action :check_user_permission, only: [:update, :destroy]
    skip_before_action :verify_authenticity_token

    before_action :process_update_filter, only: :update

    def mod_name
      Journeys::Filter
    end

    def index
      render '/response'
    end

    def create
      save_and_respond
    end

    def update
      save_and_respond
    end

    def show
      load_response_data
      render '/response'
    end

    def destroy
      @item.destroy
      head :no_content
    end

    private

    # Block v1 API access when esm_jr_contextual_fields is enabled
    # When enabled, v2 routes should be used instead
    def check_v1_access
      if Account.current.esm_jr_contextual_fields?
        render_request_error(:access_denied, 403)
        return false
      end
      true
    end

    def scoper
      current_account.custom_journey_request_filters
    end

    def save_and_respond
      if @item.save
        load_response_data
        render '/response'
      else
        render_custom_errors(@item)
      end
    end

    def load_journey_filters
      # Load custom filters (excluding advanced filters - v1 restriction)
      custom_views = get_custom_request_views
      # Load default filters
      default_views = journeys_filter_class.default_views

      # Identify editable filters (owned by current user)
      editable_views, _uneditable_views = split_views(custom_views)
      journey_request_filters = custom_views + default_views

      @response_data = {
        journey_request_filters: journey_request_filters,
        meta: { editable_filter_ids: editable_views.map { |f| f[:id] } }
      }
    end

    def validate_params
      params[cname][:query_hash] = [] if params[cname][:query_hash].blank?

      # Old v1 controller doesn't support advanced filters - reject advanced_query_hash
      filter_params = params[cname] || {}
      if filter_params.key?(:advanced_query_hash) || filter_params.key?('advanced_query_hash')
        render_request_error('advanced_query_hash is not supported in v1 API', 400)
        return false
      end

      permitted_fields = Journeys::JourneysFilterConstants.permitted_fields
      # Remove advanced_query_hash from permitted fields for old controller
      permitted_fields = permitted_fields.reject { |f| f == :advanced_query_hash || f == 'advanced_query_hash' }
      permitted_fields_with_nested = permitted_fields.map(&:to_sym) << { meta: {} }
      params[cname] = params[cname].permit(permitted_fields_with_nested)

      request_filter = Journeys::CustomJourneysFilterValidation.new(params[cname].merge(module_type: 'Journeys'))
      render_custom_errors(request_filter, true) unless request_filter.valid?(action)
    end

    def sanitize_params
      # Handle visibility restrictions (v1-specific: non-admins can only create private filters)
      if params[cname].key?(:visibility)
        visibility = params[cname].delete(:visibility)
        group_id = params[cname].delete(:group_id)

        unless privilege?(:manage_agents)
          visibility = Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]
          group_id = nil
        end

        params[cname][:visibility] = {
          visibility: visibility,
          user_id: current_user.id,
          group_id: group_id
        }
      end

      # Map API param names to deserialize_from_params expected names (v1 format)
      # This is needed because deserialize_from_params expects old format (filter_name, data_hash, etc.)
      ParamsHelper.assign_and_clean_params({
        name: :filter_name,
        query_hash: :data_hash,
        order_by: :wf_order,
        order_type: :wf_order_type,
        per_page: :wf_per_page
      }, params[cname])
    end

    def process_update_filter
      set_model_query_hash
      @item.deserialize_from_params(params[cname])
      @item.visibility = params[cname][:visibility]
      render_custom_errors(@item) if @item.validate!
    end

    def set_model_query_hash
      params[cname][:wf_model] = mod_name.to_s
      return if params[cname][:data_hash].blank?
      params[cname][:data_hash] = query_hash_class.new(params[cname][:data_hash], current_context).to_system_format
    end
    # rubocop:enable Metrics/AbcSize
    # rubocop:enable Cop/CopDisableFinder

    def get_custom_request_views
      scoper.my_journey_request_filters(current_user, :journey_request, current_account).each_with_object([]) do |filter, accessible_filters|
        unless current_user.business_agent? && !current_user.system_user?
          # Old v1 controller doesn't support advanced filters - exclude them from list
          data = (filter.data || {}).with_indifferent_access
          next if data[:advanced_data_hash].present?

          accessible_filters << {
            id: filter.id,
            name: filter.name,
            user_id: filter.user_id,
            default: false
          }
        end
      end
    end

    def journeys_filter_class
      Journeys::Filter
    end

    def starred_filter_name
      'starred_journey_request_filters'
    end

    def query_hash_class
      Journeys::JourneysFilterQueryHash
    end

    def blueprint
      Journeys::JourneyRequestFilterBlueprint
    end

    def filter_class
      Journeys::Filters::CustomJourneyRequestFilter
    end

    def required_attributes
      # Always convert to hash format for consistent handling
      if spam_or_deleted_filter?
        return blueprint.render_as_hash(@item, view: (@item.is_a?(filter_class) ? :public_api : :default_filter_view)).with_indifferent_access
      end

      attributes = blueprint.render_as_hash(@item, view: (@item.is_a?(filter_class) ? :public_api : :default_filter_view)).with_indifferent_access

      # Old v1 controller doesn't support advanced filters - exclude filters with only advanced_data_hash (404)
      if @item.is_a?(filter_class) && should_exclude_advanced_filter?
        log_and_render_404
        return nil
      end

      # Remove advanced filter fields from response (v1 restriction)
      attributes.except(:advanced_query_hash, :advanced)
    end

    def should_exclude_advanced_filter?
      data = (@item.data || {}).with_indifferent_access
      data[:advanced_data_hash].present? && data[:data_hash].blank?
    end

    def load_response_data
      attributes = required_attributes
      return if attributes.nil? # Already rendered 404 in required_attributes

      @response_data = { root_key => transform_single_response(attributes) }
      @response_data[:meta] = { unsaved_filter: unsaved_filter_meta } if params[:unsaved_filter]
    end

    def check_visibility
      return unless @item.is_a?(filter_class)

      access_denied unless current_user.system_user? || current_user.privilege?(:admin_tasks) || @item.permission?(current_user)
    end

    def transform_single_response(item)
      # Remove any advanced filter fields that might be present (v1-specific restriction)
      # item is always HashWithIndifferentAccess from required_attributes
      item = item.except(:advanced_query_hash, :advanced)
      return item unless item[:query_hash]
      result_hash = query_hash_class.new(item[:query_hash], current_context).to_json
      item[:query_hash] = result_hash[:query_hash]
      item[:meta] = result_hash[:meta] if result_hash[:meta].present?
      item[:user_id] ||= current_user.id
      item
    end

    def load_object
      api_set_locale
      @item = params[:id].integer? ? scoper.find_by(id: params[:id]) : fetch_default_filter
      log_and_render_404 if @item.nil?
    end

    def fetch_default_filter
      id = params[:id].to_s
      journeys_filter_class.default_views.find { |f| f[:id].to_s == id }
    end

    def spam_or_deleted_filter?
      @item.present? ? Journeys::JourneysFilterConstants.excluded_conditions.include?(@item[:id]) : false
    end

    def build_object
      set_model_query_hash
      @item = filter_class.deserialize_from_params(params[cname])
      @item.visibility = params[cname][:visibility]
    end

    def current_context
      @current_context ||= Account.current
    end

    def root_key
      :journey_request_filter
    end

    def require_feature
      render_request_error(:require_feature, 403) unless Account.current.features_included?(:journeys)
    end

    def check_user_permission
      return if current_user.system_user?
      access_denied unless @item.is_a?(filter_class) && (@item.user_id == current_user.id || privilege?(:view_journey_requests) || current_user.privilege?(:admin_tasks))
    end

    def cname
      :journey_request_filter
    end
  end
end
