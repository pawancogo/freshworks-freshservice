# frozen_string_literal: true
module ListView
  module RequestFiltersControllerHelper
    def scoper
      current_account.custom_offboarding_request_filters
    end

    # Activity Center - To do
    # Remove this method once the ACL is implemented for offboarding activity center

    def allowed_to_access?
      return (any_workspace_privilege?(:view_all_offboarding_requests) || current_user&.offboarding_user? || current_user&.privilege?(:admin_tasks))
    end

    def any_workspace_privilege?(privilege)
      current_user&.user_workspaces(privilege).present?
    end

    def load_object
      @item = params[:id].integer? ? scoper.find_by(id: params[:id]) : fetch_default_filter
      log_and_render_404 if @item.nil?
    end

    def validate_params
      ensure_query_hash_present
      permit_and_validate_fields
    end

    def ensure_query_hash_present
      params[cname][:query_hash] = '[]' if params[cname][:query_hash].blank?
    end

    def permit_and_validate_fields
      permitted_fields = Offboarding::OffboardingFilterConstants.permitted_fields
      params[cname] = params[cname].permit(permitted_fields)
      request_filter = Offboarding::CustomRequestFilterValidation.new(params[cname].merge(module_type: 'Offboarding'))
      render_custom_errors(request_filter, true) unless request_filter.valid?(action)
    end

    def sanitize_params
      if params[cname].key?(:visibility) # as update filter case visibility is optional
        visibility = params[cname].delete(:visibility)
        group_id = params[cname].delete(:group_id)
        unless privilege?(:manage_agents)
          visibility = ::Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]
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

      @response_data = { offboarding_request_filters: request_filters, meta: { editable_filter_ids: editable_views.map { |f| f[:id] } } }
    end

    def can_manage?(view)
      return false unless view[:id].is_a? Numeric
      current_user.is_admin? or view[:user_id] == current_user.id
    end

    def get_custom_request_views
      scoper.my_request_filters(current_user, :offboardingrequest, current_account).each_with_object([]) do |filter, accessible_filters|
        accessible_filters << {
          id: filter.id,
          name: filter.name,
          user_id: filter.user_id,
          default: false
        } unless current_user.business_agent?
      end
    end

    def request_filter_class
      Offboarding::Filter
    end

    def check_visibility
      return unless @item.is_a?(filter_class)
      access_denied unless @item.permission?(current_user) || current_user.privilege?(:admin_tasks)
    end

    def root_key
      :offboarding_request_filter
    end

    def filter_class
      Offboarding::Filters::CustomRequestFilter
    end

    def blueprint
      Offboarding::OffboardingFilterBlueprint
    end

    def build_object
      current_account.make_current
      current_user.make_current
      set_model_query_hash
      @item = filter_class.deserialize_from_params(params[cname])
      @item.workspace_id = params[:workspace_id]
      @item.visibility = params[cname][:visibility]
      # render_custom_errors(@item) if @item.validate!
    end

    def set_model_query_hash
      set_wf_model
      set_data_hash
    end

    def set_wf_model
      params[cname][:wf_model] = "Offboarding::#{mod_name}".constantize
    end

    def set_data_hash
      data_hash = params[cname][:data_hash]

      params[cname][:data_hash] = query_hash_class.new(data_hash, current_context).to_system_format unless data_hash.blank? || data_hash == '[]'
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
      Offboarding::OffboardingFilterQueryHash
    end

    def required_attributes
      return @item if spam_or_deleted_filter?
      blueprint.render_as_hash(@item, view: (@item.is_a?(filter_class) ? :public_api : :default_filter_view))
    end

    def spam_or_deleted_filter?
      @item.present? ? Offboarding::OffboardingFilterConstants.excluded_conditions.include?(@item[:id]) : false
    end

    def load_response_data
      @response_data = { root_key => transform_single_response(required_attributes) }
      @response_data[:meta] = { unsaved_filter: unsaved_filter_meta } if params[:unsaved_filter]
    end

    def validatable_workspace_id
      # changing it to nil, as ACL check need not be done for local transactional modules with global_workspace context.
      (params[:workspace_id]&.to_s == ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s) ? nil : params[:workspace_id]
    end
  end
end
