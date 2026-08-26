# frozen_string_literal: true
module Onboarding

  class RequestFiltersController < Onboarding::ApplicationController
    include ::EobConcerns::RequestFilters
    around_replica_for(actions: %i[index show])
    before_action :load_request_filters, only: :index
    # Activity Center - To do
    # before_action :check_hidden_filter, only: [:star, :unstar]
    before_action :check_user_permission, only: [:update, :destroy]
    before_action :check_visibility, only: [:show, :star, :unstar]
    before_action :process_update_filter, only: :update

    def mod_name
      'OnboardingRequest'
    end

    def index
      render '/response'
    end

    def create
      if @item.save
        load_response_data
        render '/response'
      else
        render_custom_errors(@item)
      end
    end

    def update
      if @item.save
        load_response_data
        render '/response'
      else
        render_custom_errors(@item)
      end
    end

    def show
      load_response_data
      render '/response'
    end

    def destroy
      @item.destroy
      head 204
    end

    private

    def scoper
      current_account.custom_onboarding_request_filters
    end

    def load_object
      @item = params[:id].integer? ? scoper.find_by(id: params[:id]) : fetch_default_filter
      log_and_render_404 if @item.nil?
    end

    def validate_params
      params[cname][:query_hash] = '[]' if params[cname][:query_hash].blank?
      permitted_fields = Onboarding::OnboardingFilterConstants.permitted_fields
      params[cname] = params[cname].permit(permitted_fields)
      request_filter = Onboarding::CustomRequestFilterValidation.new(params[cname].merge(module_type: 'Onboarding'))
      render_custom_errors(request_filter, true) unless request_filter.valid?(action)
    end

    def sanitize_params
      if params[cname].key?(:visibility) # as update filter case visibility is optional
        visibility = params[cname].delete(:visibility)
        group_id = params[cname].delete(:group_id)
        unless privilege?(:manage_agents)
          visibility = Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]
          group_id = nil
        end
        params[cname][:visibility] = { visibility: visibility, user_id: current_user.id, group_id: group_id }
      end
      ParamsHelper.assign_and_clean_params({name: :filter_name, query_hash: :data_hash, order_by: :wf_order, order_type: :wf_order_type, per_page: :wf_per_page}, params[cname])
    end

    def fetch_default_filter
      request_filter_class.default_views.detect { |f| f[:id] == params[:id] }
    end

    def load_request_filters
      custom_views  = get_custom_request_views
      default_views = request_filter_class.default_views

      editable_views, _uneditable_views = split_views(custom_views)
      request_filters = custom_views + default_views

      @response_data = { onboarding_request_filters: request_filters, meta: { editable_filter_ids: editable_views.map { |f| f[:id] } } }
    end

    def can_manage? view
      return false unless view[:id].is_a? Numeric
      current_user.is_admin? or view[:user_id] == current_user.id
    end

    def get_custom_request_views
      scoper.my_request_filters(current_user, :onboardingrequest, current_account).each_with_object([]) do |filter, accessible_filters|
        accessible_filters << {
          id: filter.id,
          name: filter.name,
          user_id: filter.user_id,
          default: false
        } unless current_user.business_agent?
      end
    end

    def request_filter_class
      Onboarding::Filter
    end

    def check_visibility
      return unless @item.is_a?(filter_class)
      access_denied unless current_user.privilege?(:admin_tasks) || @item.permission?(current_user)
    end

    def root_key
      :onboarding_request_filter
    end

    def filter_class
      Onboarding::Filters::CustomRequestFilter
    end

    def blueprint
      Onboarding::OnboardingFilterBlueprint
    end

    def build_object
      current_account.make_current
      current_user.make_current
      set_model_query_hash
      @item = filter_class.deserialize_from_params(params[cname])
      @item.visibility = params[cname][:visibility]
      # render_custom_errors(@item) if @item.validate!
    end

    def set_model_query_hash
      params[cname][:wf_model] = "#{mod_name}".constantize
      params[cname][:data_hash] = query_hash_class.new(params[cname][:data_hash], current_context).to_system_format unless (params[cname][:data_hash].blank? || params[cname][:data_hash] == '[]')
    end

    def current_context
      @current_context ||= Account.current
    end

    def process_update_filter
      set_model_query_hash
      @item.deserialize_from_params(params[cname])
      @item.visibility = params[cname][:visibility]
      render_custom_errors(@item) if @item.validate!
    end

    def load_object
      current_account.make_current
      current_user.make_current
      @item = params[:id].integer? ? scoper.find_by(id: params[:id]) : fetch_default_filter
      log_and_render_404 if @item.nil?
    end

    def check_user_permission
      access_denied unless @item.is_a?(filter_class) && (@item.user_id == current_user.id || privilege?(:manage_agents) || current_user.privilege?(:admin_tasks))
    end

    def transform_single_response(item)
      return item unless item[:query_hash]
      # transform query hash to a presentable form
      result_hash = query_hash_class.new(item[:query_hash], current_context).to_json
      item[:query_hash] = result_hash[:query_hash]
      item[:meta] = result_hash[:meta] if result_hash[:meta].present?
      item[:user_id] = item[:user_id] || current_user.id
      item
    end

    def query_hash_class
      Onboarding::OnboardingFilterQueryHash
    end

    def required_attributes
      return @item if spam_or_deleted_filter?
      blueprint.render_as_hash(@item, view: (@item.is_a?(filter_class) ? :public_api : :default_filter_view))
    end

    def spam_or_deleted_filter?
      @item.present? ? OnboardingFilterConstants.excluded_conditions.include?(@item[:id]) : false
    end

    def load_response_data
      @response_data = { root_key => transform_single_response(required_attributes) }
      @response_data[:meta] = { unsaved_filter: unsaved_filter_meta } if params[:unsaved_filter]
    end

    def starred_filter_name
      'starred_onboarding_request_filters'
    end
  end
end
