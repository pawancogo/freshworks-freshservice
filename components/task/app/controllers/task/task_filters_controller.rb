# frozen_string_literal: true
module Task
  class TaskFiltersController < Task::ApplicationController
    include Task::TaskFilterMethods

    before_action :load_task_filters, only: :index
    before_action :validate_visibility, only: :show
    before_action :check_permission, only: [:update, :destroy]
    before_action :process_update_filter_params, only: :update

    def index
      render '/response'
    end

    def show
      load_response_data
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

    def star
      ids = current_user.starred_task_filters
      unless ids.include?(@item[:id])
        current_user.starred_task_filters = (ids << @item[:id]) & (scoper.where(id: ids).ids + Task::Filters::CustomTaskFilter.default_views.map { |df| df[:id] })
        current_user.update_columns(text_uc01: current_user.text_uc01.deep_merge(agent_preferences: { starred_task_filters: current_user.starred_task_filters }))
      end
      @response_data = { starred_task_filters: current_user.starred_task_filters }
      render '/response'
    end

    def unstar
      ids = current_user.starred_task_filters
      if ids.include?(@item[:id])
        ids.delete(@item[:id])
        current_user.starred_task_filters = ids & (scoper.where(id: ids).ids + Task::Filters::CustomTaskFilter.default_views.map { |df| df[:id] })
        current_user.update_columns(text_uc01: current_user.text_uc01.deep_merge(agent_preferences: { starred_task_filters: current_user.starred_task_filters }))
      end
      @response_data = { starred_task_filters: current_user.starred_task_filters }
      render '/response'
    end

    private

    def nscname
      'task_filter'
    end

    def scoper
      current_account.task_custom_filters
    end

    def load_task_filters
      custom_views = custom_task_views
      editable_views, _uneditable_views = split_views(custom_views)
      task_filters = custom_views + task_filter_class.default_views
      @response_data = { task_filters: task_filters, meta: { editable_filter_ids: editable_views.map { |f| f[:id] } } }
    end

    def task_filter_class
      Task::Filters::CustomTaskFilter
    end

    def query_hash_class
      Task::TaskFilterQueryHash
    end

    def custom_task_views
      pcr_taskable_types = Task::FilterConstants.parent_mapping_key_by_id.slice(:problem, :change, :release)
      scoper.my_filters(current_user, :ittask).each_with_object([]) do |filter, accessible_filters|
        taskable_type = filter.data[:data_hash].detect { |condition| condition['condition'].eql?('taskable_type') }
        accessible_filters << {
          id: filter.id,
          name: filter.name,
          user_id: filter.accessible.user_id,
          default: false
        } unless current_user.business_agent? && pcr_taskable_types.value?(taskable_type['value'].to_i)
      end
    end

    def validate_visibility
      return if @item[:default]
      access_denied unless @item.has_permission?(current_user)
    end

    def build_object
      set_model_query_hash
      @item = Task::Filters::CustomTaskFilter.deserialize_from_params(params[cname])
      @item.workspace_id = params[cname][:workspace_id]
      @item.visibility = params[cname][:visibility]
      render_custom_errors(@item) if @item.validate!
    end

    def load_object
      @item = params[:id].integer? ? scoper.find_by(id: params[:id]) : fetch_default_filter
      log_and_render_404 if @item.nil?
    end

    def fetch_default_filter
      task_filter_class.default_views.detect { |f| f[:id] == params[:id] }
    end

    def load_response_data
      @response_data = { task_filter: transform_system_response(system_response) }
    end

    def system_response
      blueprint.render_as_hash(@item, view: (@item.is_a?(task_filter_class) ? :public_api : :default_filter_view))
    end

    def transform_system_response(response)
      return response if response[:default]
      return response unless response[:query_hash]
      presentable_format = query_hash_class.new(response[:query_hash], current_context).to_json
      response[:query_hash] = presentable_format[:query_hash]
      response[:meta] = presentable_format[:meta] if presentable_format[:meta].present?
      item[:visibility] = Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents] if Workspace.single_workspace_mode && response[:visibility] == Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:workspace_agents]
      response
    end

    def blueprint
      Task::TaskFilterBlueprint
    end

    def set_model_query_hash
      params[cname][:wf_model] = 'Itil::ItTask'
      params[cname][:data_hash] = query_hash_class.new(params[cname][:data_hash], current_context).to_system_format if params[cname].key?(:data_hash)
    end

    def process_update_filter_params
      set_model_query_hash
      @item.deserialize_from_params(params[cname])
      @item.visibility = params[cname][:visibility]
      render_custom_errors(@item) if @item.validate!
    end

    def check_permission
      access_denied unless @item.is_a?(Task::Filters::CustomTaskFilter) && (@item.accessible.user_id == current_user.id || privilege?(:manage_agents))
    end

    def validate_params
      params[cname] = params[cname].permit(Task::FilterConstants::FILTER_PERMITTED_FIELDS)
      filter = Task::TaskCustomFilterValidation.new(params[cname])
      render_custom_errors(filter, true) unless filter.valid?(action)
    end

    def sanitize_params
      if params[cname].key?(:visibility)
        visibility, group_id = privilege?(:manage_agents) ? [ params[cname].delete(:visibility), params[cname].delete(:group_id)] : [ Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me], nil ]
        params[cname][:visibility] = { visibility: visibility, user_id: current_user.id, group_id: group_id }
      end
      ParamsHelper.assign_and_clean_params({name: :filter_name, query_hash: :data_hash, order_by: :wf_order, order_type: :wf_order_type, per_page: :wf_per_page}, params[cname])
    end

    def validatable_workspace_id
      (params[:workspace_id]&.to_s == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s) ? nil : params[:workspace_id]
    end
  end
end
