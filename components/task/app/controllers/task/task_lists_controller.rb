# frozen_string_literal: true
module Task
  class TaskListsController < Task::ApplicationController
    include Task::FreshreleaseHelper
    include Task::Filters::CustomTaskFilterMethods
    include Helpdesk::Utils::LocaleMethods
    include Itil::TaskBusinessRulesConcern
    include Task::ErrorHandler
    skip_before_action :before_load_object, :load_object, :after_load_object, only: [:index, :set_view_preference, :show_project_task]

    before_action :sanitize_params, :load_task_filter, :check_visibility, :load_personalised_columns_list, only: [:index]
    before_action :set_locale, only: [:index, :quick_action]
    before_action :parse_query_hash_params, only: [:index], if: :query_hash_present?
    before_action :assign_query_params, only: [:index]
    before_action :validate_view_preference, only: [:set_view_preference]
    before_action :check_privilege, :validate_quick_action_params, :sanitize_quick_action_params, only: [:quick_action]
    before_action :set_parent_for_quick_action, :validate_task_action_business_rules, only: [:quick_action]

    def index
      if task_search_enabled? && !from_db?
        count_only? ? render_task_count_from_es : render_task_data_from_es
      else
        count_only? ? render_task_count : render_tasks_data
      end
    end

    def set_view_preference
      current_user.update_columns(text_uc01: current_user.text_uc01.deep_merge(agent_preferences: { task_ui_preference: @preference }))
      head :no_content
    end

    def quick_action
      begin
        render_quick_action_result
      rescue => e
        NewRelic::Agent.notice_error(e)
        Rails.logger.info("error while saving task: #{e.message} - #{e.backtrace[0..10]}")
        render_errors(@item.errors)
      end
    end

    def show_project_task
      @response_data = fetch_freshrelease_task(params[:id])
      render '/response'
    end

    private

    def task_search_enabled?
      Account.current.itsm_task_search?
    end

    def blueprint
      Itil::ItTaskBlueprint
    end

    def scoper
      current_account.itil_tasks.exclude_archived_ws.excluded_tasks.permissible(current_user)
    end

    def load_object
      @item = scoper.find_by(display_id: params[:id])
      log_and_render_404 unless @item
    end

    def validate_view_preference
      @preference = params.delete(:view_preference)&.to_sym
      render_request_error(:bad_request, 400) unless Task::ApiTasksContants::TABLE_VIEW_PREFERENCES.include?(@preference)
    end

    def load_task_filter
      filter_id = params[:filter]
      valid_custom_filter = custom_filter?(filter_id)
      @task_filter = valid_custom_filter ? Account.current.task_custom_filters.find(filter_id) : get_default_view(filter_id)
      return unless valid_custom_filter && params[:query_hash].blank?

      params.delete(:query_hash)
      if params.key?(:order_type) && params.key?(:order_by)
        params.merge!(@task_filter.attributes['data'].slice(:data_hash))
      else
        params.merge!(@task_filter.attributes['data'].slice(:data_hash, :wf_order, :wf_order_type))
      end
    end

    def check_visibility
      access_denied if @task_filter.is_a?(Task::Filters::CustomTaskFilter) && !@task_filter.has_permission?(current_user)
    end

    def load_personalised_columns_list
      personalised_columns = User.current.task_personalised_columns_view.in_workspace(current_context).first
      params[:personalised_columns] = personalised_columns.present? ? personalised_columns.data_set['columns'].symbolize_keys!.keys : Task::ApiTasksContants::HEADER_COLUMNS.map(&:to_sym)
    end

    def custom_filter?(filter_id)
      Integer(filter_id.to_s)
    rescue ArgumentError
      false
    else
      true
    end

    def get_default_view(filter_id)
      filter_class.default_views.detect { |x| x[:id].eql?(filter_id) }
    end

    def validate_filter_params
      super([:filter, :query_hash, :order_type, :order_by, :only, :from_db])
    end

    def count_only?
      params[:only].eql?('count')
    end

    def from_db?
      params[:from_db].present?
    end

    def render_tasks_data
      fetch_filter_matching_tasks
      if load_freshrelease_tasks?(@filter_conditions) && tasks_present_in_freshrelease?
        render_all_tasks
      else
        pagy_obj, items = pagy_countless(@all_items, page: ((page < 1) ? 1 : page), items: per_page)
        meta = { offset: pagy_obj.offset, has_next: pagy_obj.next.present? }
        meta[:count] = @all_items.size if task_search_enabled?
        render_view(blueprint, items, :ok, view: :table_ui_private, root: :tasks, include: params[:personalised_columns], meta: meta)
      end
    end

    def render_task_data_from_es
      begin
        fetch_filter_matching_tasks_from_es
        @response_data = { tasks: @all_items, meta: build_es_pagination_meta }
        render '/response'
      rescue => e
        @service_error = "SearchService Error - #{e.message}"
        backtrace_info = e.backtrace&.first(5)&.join("\n") || 'No backtrace available'
        Rails.logger.info("#{@service_error} for account id #{Account.current.id} and user_id #{User.current.id} in ES Task Filter Search\nBacktrace:\n#{backtrace_info}")
        NewRelic::Agent.notice_error(e, { account_id: Account.current.id, message: "Error in Task ES Filter Search - #{@service_error}", backtrace: backtrace_info })
        render_tasks_data
      end
    end

    def build_es_pagination_meta
      { offset: @es_filter_obj.offset, has_next: @es_filter_obj.next.present?, count: @es_filter_obj.count }
    end

    def render_task_count_from_es
      begin
        fetch_filter_matching_tasks_from_es
        total_task_count = @es_filter_obj.count
        @response_data = { tasks: [], count: total_task_count }
        render '/response'
      rescue => e
        @service_error = "SearchService Error - #{e.message}"
        backtrace_info = e.backtrace&.first(5)&.join("\n") || 'No backtrace available'
        Rails.logger.info("#{@service_error} for account id #{Account.current.id} and user_id #{User.current.id} in ES Task Filter Search\nBacktrace:\n#{backtrace_info}")
        NewRelic::Agent.notice_error(e, { account_id: Account.current.id, message: "Error in Task ES Filter Search - #{@service_error}", backtrace: backtrace_info })
        render_task_count
      end
    end

    def render_all_tasks
      @response_data = blueprint.render_as_hash(fetch_tasks_from_freshservice, { view: :table_ui_private, root: :tasks, include: params[:personalised_columns] } )
      all_task_response = merge_all_tasks(@response_data, filter_tasks_from_freshrelease)
      meta = { offset: ((page - 1) * per_page), has_next: next_page_present?(all_task_response.count) }
      meta[:count] = all_task_response.size if task_search_enabled?
      @response_data[:tasks] = all_task_response.slice( meta[:offset], per_page )
      @response_data.merge!(meta: meta)
      render '/response'
    end

    def next_page_present?(total_task_count)
      (total_task_count - (page * per_page)) > 0 || (@freshrelease_tasks[:count] - (page * per_page)) > 0
    end

    def fetch_tasks_from_freshservice
      all_tasks = (1..page).each_with_object([]) do |index_page, arr|
        _pagy_obj, items = pagy_countless(@all_items, page: index_page, items: per_page)
        arr << items
      end
      all_tasks.flatten
    end

    def filter_tasks_from_freshrelease
      return @freshrelease_tasks if defined?(@freshrelease_tasks)
      fr_params = {}
      fr_params[:order_by] = params[:order_by] || params[:wf_order]
      fr_params[:order_type] = params[:order_type] || params[:wf_order_type]
      fr_params[:selected_columns] = params[:personalised_columns]
      fr_params.merge!( { page: page, per_page: per_page } )
      @freshrelease_tasks = load_freshrelease_project_tasks(@filter_conditions, fr_params, count_only?)
      @freshrelease_tasks
    end

    def tasks_present_in_freshrelease?
      filter_tasks_from_freshrelease[:count] > 0
    end

    def merge_all_tasks(fs_tasks, fr_tasks)
      sort_order = params[:wf_order_type] || DEFAULT_SORT_BY
      sort_column = params[:wf_order] || DEFAULT_SORT_COLUMN
      final_resp = fs_tasks[:tasks] + fr_tasks[:with_due_date]
      final_resp += fr_tasks[:without_due_date] if sort_column.eql?(DEFAULT_SORT_COLUMN)
      final_resp.sort_by! { |x| x[sort_column.to_sym] }
      final_resp.reverse! if sort_order.eql?(DEFAULT_SORT_BY)
      final_resp += fr_tasks[:without_due_date] if sort_column.eql?('due_date')
      final_resp
    end

    def render_task_count
      total_task_count = fetch_filter_matching_tasks.size
      total_task_count += filter_tasks_from_freshrelease.dig(:count) if load_freshrelease_tasks?(@filter_conditions)
      @response_data = { tasks: [], count: total_task_count }
      render '/response'
    end

    def fetch_tasks
      Account.current.itil_tasks.permissible(User.current)
    end

    def fetch_filter_matching_tasks_from_es
      filter_builder = Task::Filters::EsFilterBuilder.new(
        filter_name: params[:filter] || 'my_tasks',
        params: params,
        request_id: request.uuid
      )
      @es_filter_obj = Filter::TaskEsFilter.new(filter_builder.build_execution_params, filter_builder.parent_module_name, filter_builder.request_id)
      @all_items = @es_filter_obj.filter
      @all_items
    end

    def fetch_filter_matching_tasks
      @all_items, @filter_conditions = fetch_tasks.filter_records(params: params, filter: filter_class.to_s)
      @all_items
    end

    def filter_class
      Task::Filters::CustomTaskFilter
    end

    def query_hash_present?
      params[:query_hash].present?
    end

    def parse_query_hash_params
      return unless validate_query_hash_params(JSON.parse(params[:query_hash]))
      params[:query_hash] = Task::TaskFilterQueryHash.new(JSON.parse(params[:query_hash]), current_context).to_system_format.to_json
    end

    def validate_query_hash_params(filter_query_hash)
      selected_entity = filter_query_hash.detect { |x| x['condition'].eql?('taskable_type') }
      render_errors( { query_hash: :invalid_value} ) and return if selected_entity.nil?
      parent_mod_id = selected_entity['value'].first.to_i
      # validation for unsupported taskable_type values
      allowed_parent_mod_ids = Task::FilterConstants.parent_mapping_id_by_key.keys + [Task::FilterConstants::FILTER_ALL_PARENT_TYPES]
      render_errors({ query_hash: :invalid_value }) and return false unless allowed_parent_mod_ids.include?(parent_mod_id)
      custom_field_names = task_filter_custom_fields(parent_mod_id).map(&:name)
      parent_type = Task::FilterConstants.parent_mapping_id_by_key[parent_mod_id]
      filter_query_hash.each do |query|
        query_validator = Task::TaskFilterQueryHashValidation.new(query, custom_field_names, parent_type)
        render_errors( { query_hash: query_validator.errors[:value][0]} ) and return unless query_validator.valid?
      end
      true
    end

    def assign_query_params
      ParamsHelper.assign_and_clean_params({ query_hash: :data_hash, order_type: :wf_order_type, order_by: :wf_order}, params)
    end

    def validate_quick_action_params
      params[cname].permit(Task::ApiTasksContants::QUICK_ACTION_PARAMS)
      quick_update_validation = Task::QuickActionValidation.new(params[cname], @item)
      render_errors(quick_update_validation.errors, quick_update_validation.error_options) unless quick_update_validation.valid?
    end

    def sanitize_quick_action_params
      set_quick_action_values
      quick_update_delegator = Task::QuickActionDelegator.new(params[cname], @item)
      render_errors(quick_update_delegator.errors, {} ) unless quick_update_delegator.valid?
    end

    def check_privilege
      return access_denied unless @item.editable?(User.current.memoised_agent_group_ids)
    end

    def set_quick_action_values
      @task_params = {}
      if params[:assign].eql?('agent_group')
        group_id, owner_id = params[cname][:value], params[cname][:sub_value]
        @task_params[:group_id], @task_params[:owner_id] = group_id, owner_id
        @item.group_id = group_id
        @item.owner_id = owner_id
      else
        @item.public_send("#{params[:assign]}=" , params[cname][:value])
        @task_params[params[:assign].to_sym] = params[cname][:value]
      end
    end

    def sanitize_params
      params[:order_by] = 'created_at' unless params[:order_by].nil? || Task::ApiTasksContants::SUPPORTED_ORDER_BY_COLUMNS.include?(params[:order_by])
      params[:order_type] = 'desc' unless params[:order_type].nil? || Task::ApiTasksContants::ORDER_TYPE.include?(params[:order_type])
    end

    def render_quick_action_result
      result = Task::TaskActionService.call(item: @item, task_params: @task_params, parent_obj: @item.taskable, action: :update, options: {private_api?: true}) if @item.changed?
      if result.present?
        if result.success
          @item = result.item
          quick_action_success_response
        else
          handle_task_errors(result)
        end
      else
        quick_action_success_response
      end
    end

    def quick_action_success_response
      @response_data = { task: blueprint.render_as_hash(@item, { view: :table_ui_private, include: [:assigned_to, :parent_id] }) }
      render '/response', status: :ok
    end

    # BR validation methods for quick actions
    def set_parent_for_quick_action
      @parent = @item.taskable
    end
  end
end
