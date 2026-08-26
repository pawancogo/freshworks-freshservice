# frozen_string_literal: true
module Task
  module Filters
    class CustomTaskFilter < Itil::Filters::ItilFilter
      include Task::Filters::CustomTaskFilterMethods
      include WorkspaceMultiselectFilterAccessibleHelper

      def self.parent_type_condition(parent_mod)
        { 'condition' => 'taskable_type', 'operator' => 'is_in', 'value' => ["#{TASK_PARENT_MAPPING_KEY_BY_ID[parent_mod]}"], 'ff_name' => 'default', 'type' => 'default' }
      end

      def self.owned_entity_condition
        { 'condition' => 'parent_owner_id', 'operator' => 'is_in', 'value' => ['0'], 'ff_name' => 'default', 'type' => 'default' }
      end

      def self.workspace_condition
        { 'condition' => 'workspace_id', 'operator' => 'is_in', 'value' => [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s], 'ff_name' => 'default', 'type' => 'default' }
      end

      def self.parent_workspace_condition
        { 'condition' => 'parent_workspace_id', 'operator' => 'is_in', 'value' => [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s], 'ff_name' => 'default', 'type' => 'default' }
      end

      def self.created_at_condition(time_value)
        { 'condition' => 'created_at', 'operator' => 'is_greater_than', 'value' => time_value, 'ff_name' => 'default', 'type' => 'default' }
      end

      TASK_DEFAULT_FILTERS = {
        'my_tasks'         =>   [{ 'condition' => 'owner_id', 'operator' => 'is_in', 'value' => ['0'], 'ff_name' => 'default', 'type' => 'default' }, { 'condition' => 'taskable_type', 'operator' => 'is_in', 'value' => ['0'], 'ff_name' => 'default', 'type' => 'default' }, created_at_condition('six_months')],
        'my_group_tasks'   =>   [{ 'condition' => 'group_id', 'operator' => 'is_in', 'value' => ['0'], 'ff_name' => 'default', 'type' => 'default' }, { 'condition' => 'taskable_type', 'operator' => 'is_in', 'value' => ['0'], 'ff_name' => 'default', 'type' => 'default' }, created_at_condition('six_months')],
        'my_ticket_tasks'  =>   [parent_type_condition(:ticket), owned_entity_condition, created_at_condition('six_months')],
        'my_problem_tasks' =>   [parent_type_condition(:problem), owned_entity_condition, created_at_condition('six_months')],
        'my_change_tasks'  =>   [parent_type_condition(:change), owned_entity_condition, created_at_condition('six_months')],
        'my_release_tasks' =>   [parent_type_condition(:release), owned_entity_condition, created_at_condition('six_months')],
        'all_ticket_tasks' =>   [parent_type_condition(:ticket), created_at_condition('six_months')],
        'all_problem_tasks' =>  [parent_type_condition(:problem), created_at_condition('six_months')],
        'all_change_tasks' =>   [parent_type_condition(:change), created_at_condition('six_months')],
        'all_release_tasks' =>  [parent_type_condition(:release), created_at_condition('six_months')]
      }.deep_freeze

      TASK_DEFAULT_FILTERS_ESM = {
        'my_tasks'         => [workspace_condition, parent_workspace_condition, { 'condition' => 'owner_id', 'operator' => 'is_in', 'value' => ['0'], 'ff_name' => 'default', 'type' => 'default' }, { 'condition' => 'taskable_type', 'operator' => 'is_in', 'value' => ['0'], 'ff_name' => 'default', 'type' => 'default' }, created_at_condition('six_months')],
        'my_group_tasks'   => [workspace_condition, parent_workspace_condition, { 'condition' => 'group_id', 'operator' => 'is_in', 'value' => ['0'], 'ff_name' => 'default', 'type' => 'default' }, { 'condition' => 'taskable_type', 'operator' => 'is_in', 'value' => ['0'], 'ff_name' => 'default', 'type' => 'default' }, created_at_condition('six_months')],
        'my_ticket_tasks'  => [workspace_condition, parent_workspace_condition, parent_type_condition(:ticket), owned_entity_condition, created_at_condition('six_months')],
        'my_problem_tasks' => [workspace_condition, parent_workspace_condition,  parent_type_condition(:problem), owned_entity_condition, created_at_condition('six_months')],
        'my_change_tasks'  => [workspace_condition, parent_workspace_condition,  parent_type_condition(:change), owned_entity_condition, created_at_condition('six_months')],
        'my_release_tasks' => [workspace_condition, parent_workspace_condition, parent_type_condition(:release), owned_entity_condition, created_at_condition('six_months')],
        'all_ticket_tasks' => [workspace_condition, parent_workspace_condition, parent_type_condition(:ticket), created_at_condition('six_months')],
        'all_problem_tasks' => [workspace_condition, parent_workspace_condition, parent_type_condition(:problem), created_at_condition('six_months')],
        'all_change_tasks' => [workspace_condition, parent_workspace_condition, parent_type_condition(:change), created_at_condition('six_months')],
        'all_release_tasks' => [workspace_condition, parent_workspace_condition, parent_type_condition(:release), created_at_condition('six_months')]
      }.deep_freeze

      PARENT_DEPENDENT_FILTERS = [:status, :due_date].freeze

      def self.get_query_hash(filter_name)
        default_filter = Workspace.multi_workspace_mode? ? TASK_DEFAULT_FILTERS_ESM : TASK_DEFAULT_FILTERS
        default_filter[filter_name]
      end

      def self.default_views
        ((Account.current.features_included?(:itil_modules) && User.current.it_agent?) ? DEFAULT_VISIBLE_TASK_FILTERS : DEFAULT_VISIBLE_NON_ITIL_TASK_FILTERS).map do |i| {
            id: i,
            name: I18n.t("itil.it_tasks.filter_views.#{i}"),
            default: true
          }
        end
      end

      # Returns custom task filters accessible to the given user
      def self.my_task_filters(user)
        pcr_taskable_types = Task::FilterConstants::TASK_PARENT_MAPPING_KEY_BY_ID.slice(:problem, :change, :release)
        Account.current.task_custom_filters.my_filters(user, :ittask).select do |filter|
          next false if filter.accessible.visibility == Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:multi_workspace_agents] && !Account.current.msp_ws_multi_select?
          taskable_type = filter.data[:data_hash]&.detect { |condition| condition['condition'].eql?('taskable_type') }
          !(user.business_agent? && pcr_taskable_types.value?(taskable_type['value'].to_i))
        end
      end

      def self.deserialize_from_params(params)
        filter = Account.current.task_custom_filters.new(params[:wf_model] || MODEL_NAME)
        filter.deserialize_from_params(params)
      end

      # Extract parent module name from filter conditions (data_hash)
      def self.parent_module_from_conditions(data_hash)
        extract_parent_module_from_conditions(data_hash)
      end

      def self.extract_parent_module_from_conditions(query_hash)
        Task::FilterConstants::TASK_PARENT_MAPPING_ID_BY_KEY[fetch_parent_id_from_query_hash(query_hash)]
      end

      def self.fetch_parent_id_from_query_hash(query_hash)
        value = query_hash.detect { |x| x['condition'].eql?('taskable_type') }['value']
        value.is_a?(Array) ? value.first.to_i : value.to_i
      end

      # Checks if the given user has permission to access this filter
      # Returns true if any accessible rule grants access to the user
      def has_permission?(user)
        user_workspace_ids = user.user_workspaces_for_privileges(Task::FilterConstants::TASK_VIEW_PRIVILEGES).map(&:display_id)
        user_group_ids = user.agent_groups.pluck(:group_id).to_set

        accessibles.any? { |accessible| user_can_access?(accessible, user, user_workspace_ids, user_group_ids) }
      end

      # Determines if a user can access based on a specific accessible rule
      def user_can_access?(accessible, user, user_workspace_ids, user_group_ids)
        return true if accessible.all_agents?
        return true if accessible_for_current_user?(accessible, user)
        return true if accessible_for_user_group?(accessible, user_group_ids)
        return true if accessible_for_workspace_agents?(accessible, user_workspace_ids)
        return true if accessible_for_multi_workspace_agents?(accessible, user_workspace_ids)

        false
      end

      def definition
        @definition ||= begin
          field_operator_mapping_hsh = {}
          query_hash.each do |filter|
            field_operator_mapping_hsh[filter['condition']&.to_sym] = filter['operator']&.to_sym
          end
          defs = {}
          DEFAULT_COLUMN_NAME_BY_CONTAINER.each do |default_fld_name, container|
            defs[default_fld_name] = { operator: get_op_list(container), get_op_list(container).to_sym => container, name: default_fld_name, container: container  }
          end
          handle_date_range_supported_fields(field_operator_mapping_hsh, defs, :due_date)
          parent_id = fetch_parent_id(query_hash)
          handle_parent_dependent_fields(field_operator_mapping_hsh, defs, parent_id)
          construct_custom_field_container(defs, field_operator_mapping_hsh, parent_id)
          defs
        end
      end

      # Since we are supporting date-range values for due date in tasks filtering.
      def handle_date_range_supported_fields(field_operator_mapping_hsh, defs, fld_name)
        return unless field_operator_mapping_hsh.key?(fld_name) && field_operator_mapping_hsh[fld_name].eql?(TIME_RANGE_SUPPORTED_OPERATOR.to_sym)
        defs[fld_name] = { operator: get_op_list(TIME_RANGE_CONTAINER), get_op_list(TIME_RANGE_CONTAINER).to_sym => DUE_BY_CONTAINER, name: fld_name, container: DUE_BY_CONTAINER  }
      end

      # add parent_id to parent dependent filters
      def handle_parent_dependent_fields(field_operator_mapping_hsh, defs, parent_id)
        PARENT_DEPENDENT_FILTERS.each do |filter|
          next unless defs.dig(filter)
          defs[filter].merge!(field_options: { parent_id: parent_id })
        end
      end

      def construct_custom_field_container(defs, field_operator_mapping_hsh, parent_id)
        task_filter_custom_fields(parent_id).each do |custom_fld|
          field_id = "itil_task_field_data.#{custom_fld.column_name}".to_sym
          next if field_operator_mapping_hsh[field_id].nil?
          custom_fld_operator = field_operator_mapping_hsh[field_id]
          defs[field_id] = { operator: custom_fld_operator, custom_fld_operator.to_sym => get_container_from_field(custom_fld), name: custom_fld_name_with_model(custom_fld.name), container: get_container_from_field(custom_fld) }
          defs[field_id].merge!(field_options: { date_only_field: custom_fld.date_only? } ) if date_type_field?(custom_fld)
        end
      end

      def date_type_field?(fld)
        fld.field_type.eql?(:custom_date)
      end

      def results
        all_conditions = sql_conditions
        select_str = "#{MODEL_NAME.constantize.table_name}.*"
        all_joins = custom_field_joins if all_conditions[0].include?('itil_task_field_data')
        @preload_associations = []
        @preload_associations += [:owner, :group] if @personalised_columns.include?(:assigned_to)
        @preload_associations << :taskable if (PARENT_ENTITY_HEADER_COLUMNS & @personalised_columns).any?
        recs = model_class.select(select_str).where(all_conditions).joins(all_joins).preload(@preload_associations)
        recs = recs.order(sort_order_query)
        return recs, @freshrelease_conditions
      end

      def custom_field_joins
        ['INNER JOIN itil_task_field_data ON itil_task_field_data.it_task_id = itil_tasks.id and  itil_task_field_data.account_id = itil_tasks.account_id ']
      end

      def get_joins(all_conditions)
        all_joins = ['']
        all_joins = custom_field_joins if all_conditions.first.include?('itil_task_field_data')
        all_joins
      end

      def deserialize_from_params(params)
        initialize_filter_params(params)
        self.model_class_name = params[:wf_model] if params[:wf_model]
        self.id   =  params[:wf_id].to_i  if params[:wf_id].present?
        self.name =  params[:filter_name].to_s.strip if params[:filter_name].present?
        action_hash = fetch_task_filter_conditions(params)
        self.query_hash = action_hash
        action_hash.each do |filter|
          add_condition(filter['condition'], filter['operator'].to_sym, filter['value'])
        end
        return self
      end

      def initialize_filter_params(params)
        @conditions = []
        @match = :and
        @key                  = params[:wf_key] || id.to_s
        @per_page             = params[:wf_per_page] || default_per_page
        @page                 = params[:page] || 1
        @order_type           = params[:wf_order_type] || default_order_type
        @order                = params[:wf_order] || default_order
        @count_only           = params[:count_only] || false
        @personalised_columns = params[:personalised_columns] if params[:personalised_columns]
      end

      def fetch_task_filter_conditions(params)
        if params[:data_hash].blank?
          default_filter_hash(params[:filter])
        else
          params[:data_hash].kind_of?(Array) ? params[:data_hash] : ActiveSupport::JSON.decode(params[:data_hash])
        end
      end

      def sql_conditions(params = {})
        @sql_conditions  ||= begin
          @freshrelease_conditions = {}
          all_sql_conditions = []
          all_sql_conditions << all_sql_conditions.first.to_s.dup
          conditions.each do |condition|
            value_before_handling = condition.container.value.split(',')
            handle_special_values(condition, params)
            sql_condition = condition.container.sql_condition
            construct_freshrelease_conditions(condition, value_before_handling)
            raise Wf::FilterException.new(ErrorConstants::ERROR_MESSAGES[:unsupported_filter_operator] % { container_name: "#{condition.container.class.name}" }) if sql_condition.nil?
            all_sql_conditions[0] << ' AND ' if all_sql_conditions[0].size > 0
            all_sql_conditions[0] << sql_condition[0]
            append_condition_values(all_sql_conditions, sql_condition)
          end
          all_sql_conditions
        end
      end

      def construct_freshrelease_conditions(condition, value_before_handling)
        if Task::FilterConstants::TASK_FILTERING_WORKSPACE_FIELDS.include?(condition.key)
          @freshrelease_conditions[condition.key] = value_before_handling
        else
          @freshrelease_conditions[condition.key] = condition.container.values
        end
      end

      def append_condition_values(all_sql_conditions, sql_condition)
        sql_condition[1..-1].each do |c|
          all_sql_conditions << c
        end
      end

      def default_filter_hash(filter_name)
        filter_name = filter_name.presence || 'my_tasks'
        default_filter = Workspace.multi_workspace_mode? ? TASK_DEFAULT_FILTERS_ESM : TASK_DEFAULT_FILTERS
        default_filter[filter_name]
      end

      def default_order
        'created_at'
      end

      def sort_order_query
        "itil_tasks.#{@order} #{@order_type}"
      end

      def priv_present_in_workspace?(user)
        user.user_workspaces_for_privileges(Task::FilterConstants::TASK_VIEW_PRIVILEGES).map(&:display_id).include?(workspace_id)
      end

      def fetch_parent_id(query_hash)
        value = query_hash.detect { |x| x['condition'].eql?('taskable_type') }['value']
        value.is_a?(Array) ? value.first.to_i : value.to_i
      end

      # Returns the data_has from the filter's stored data
      def fetch_data_hash
        return nil if data.blank?
        data[:data_hash]
      end

      def extract_parent_module_from_conditions
        query_hash = fetch_data_hash
        return nil if query_hash.blank?
        Task::FilterConstants::TASK_PARENT_MAPPING_ID_BY_KEY[fetch_parent_id(query_hash)]
      end
    end
  end
end
