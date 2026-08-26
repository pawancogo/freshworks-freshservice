# frozen_string_literal: true

module Filter
  class TaskEsFilter
    include Dashboard::Search::QueryHelper
    include Task::FreshreleaseHelper

    PERMITTED_ARGS = [:filter_name, :data_hash, :conditions, :page, :per_page, :query_hash, :wf_order, :wf_order_type, :search_preload_models, :blueprint_includes].freeze
    DEFAULT_CONDITIONS = [
      {
        'condition' => 'deleted', 'operator' => 'is', 'value' => false
      }
    ].deep_freeze

    ES_CONTEXT = {
      documents: 'taskanalytics',
      search_type: 'Itil::ItTask',
      context: :searchTaskApi
    }.freeze

    attr_accessor :args, :next, :count, :offset
    attr_reader :parent_module_name, :from_search_filter

    def initialize(filter_params, parent_module_name, request_id = nil, from_search_filter: false)
      @args = filter_params.slice(*PERMITTED_ARGS).to_h.with_indifferent_access
      @next = true
      @offset = 0
      @request_id = request_id
      @parent_module_name = parent_module_name
      @from_search_filter = from_search_filter
    end

    def filter
      set_default_args
      get_task_ids(fql_query)
    end

    def fql_query
      args[:conditions] = fetch_filter_conditions
      fr_filter_conditions = args[:conditions].deep_dup
      itil_query = build_itil_fql_query(args[:conditions])
      fr_query = build_fr_fql_query(fr_filter_conditions)

      return itil_query if fr_query.blank?
      return fr_query if itil_query.blank?
      "(#{itil_query} OR (#{fr_query}))"
    end

    def global_search_fql_query
      args[:conditions] = fetch_filter_conditions
      exclude_archived_ticket_fql = "-taskable_type:'Helpdesk::ArchivedDB::Ticket'"
      transformed_query = transform_fields(args[:conditions], task_module_name, true)
      return transformed_query if transformed_query.blank?
      Search::Fql.create_from_query(transformed_query).f_and(exclude_archived_ticket_fql).to_s
    end

    private

    def fetch_filter_conditions
      filter_hash = args[:data_hash]
      parsed_conditions = filter_hash.nil? ? [] : (filter_hash.is_a?(String) ? JSON.parse(filter_hash) : filter_hash)
      DEFAULT_CONDITIONS + parsed_conditions
    end

    def build_itil_fql_query(conditions)
      return if load_only_freshrelease_tasks?(conditions)
      exclude_archived_ticket_fql = "-taskable_type:'Helpdesk::ArchivedDB::Ticket'"
      transformed_query = transform_fields(args[:conditions], task_module_name, true)
      return transformed_query if transformed_query.blank?
      Search::Fql.create_from_query(transformed_query).f_and(exclude_archived_ticket_fql).to_s
    end

    def task_module_name
      parent_module_name ? "#{parent_module_name}_tasks" : 'all_tasks'
    end

    def build_fr_fql_query(conditions)
      transformed_conditions = transform_es_conditions_to_hash(conditions)
      transformed_conditions.delete(:deleted)
      return '' unless load_freshrelease_tasks?(transformed_conditions)

      add_fr_query(conditions, transformed_conditions)
    end

    def load_only_freshrelease_tasks?(conditions)
      conditions.any? { |condition| condition['condition'] == 'taskable_type' && condition['value'].include?('101') }
    end

    def get_task_ids(fql_query)
      fetch_list_view_records(fql_query)
    end

    def fetch_list_view_records(fql_query)
      return [] if fql_query.blank?
      Rails.logger.info("Account ID: #{Account.current.id}, User ID: #{User.current.id}, fql_query: #{fql_query}")
      task_document = get_list_view_document(fql_query)
      search_response = SearchClient::Client.new(Account.current.id, UUIDTools::UUID.timestamp_create.hexdigest, false, true).get_listview(task_document).records
      @count = search_response['total']
      skip_permission = my_tasks_view?
      get_task_records(search_response['results'], !skip_permission)
    end

    def get_list_view_document(es_query)
      task_document = SearchClient::SearchDocument.new(ES_CONTEXT[:documents])
      task_document.freshquery = es_query
      task_document.per_page = search_args[:size]
      task_document.page = search_args[:page]
      task_document.sort_by = search_args[:sort_by]
      task_document.sort_direction = search_args[:sort_direction]
      task_document
    end

    def set_default_args
      # Set default pagination and sorting if not present
      args[:page] ||= ApiSearchConstants::DEFAULT_PAGE
      args[:per_page] ||= ApiSearchConstants::MAX_ITEMS_PER_PAGE
      args[:wf_order] ||= ApiSearchConstants::SORT_BY
      args[:wf_order_type] ||= ApiSearchConstants::SORT_DIRECTION
      calc_tasks_offset
    end

    def calc_tasks_offset
      page_size = args[:per_page].to_i
      page_num = args[:page].to_i
      @offset = page_size * (page_num - 1)
    end

    def search_args
      # As search supports records only till 10k, when per_page is 30, the last page will have 10 left out records, which can be fetched using per_page 10 and page 1000
      args[:page], args[:per_page] = [1000, 10] if args[:page].to_i.eql?(334) && args[:per_page].to_i.eql?(30)
      {
        sort_by: args[:wf_order],
        sort_direction: args[:wf_order_type],
        size: (args[:per_page]).to_i,
        page: (args[:page]).to_i,
        account_id: Account.current.id
      }
    end

    def my_tasks_view?
      args[:filter_name].eql?('my_tasks')
    end

    def get_task_records(task_ids, apply_permission = true)
      Rails.logger.debug("ES_Filter_Response - acc_id #{Account.current.id}, Filter #{args[:filter_name]}, Page #{search_args[:page]} task ids are #{task_ids.inspect}")
      itil_task_ids, freshrelease_task_ids = partition_task_ids(task_ids)

      itil_tasks = fetch_itil_task_records(itil_task_ids, apply_permission)
      freshrelease_tasks = fetch_freshrelease_task_records(freshrelease_task_ids)

      matched_tasks = merge_task_records(task_ids, itil_tasks, freshrelease_tasks) # to retain the ES order
      matched_tasks_size = matched_tasks.size
      reset_pagy_data(matched_tasks_size) if matched_tasks_size != search_args[:size]
      log_mismatch_ids(itil_task_ids, itil_tasks) if itil_tasks.size != itil_task_ids.size
      matched_tasks
    end

    def partition_task_ids(task_ids)
      task_ids.partition { |id| numeric_task_id?(id) }
    end

    def numeric_task_id?(task_id)
      task_id.to_s.match?(/\A\d+\z/)
    end

    def fetch_itil_task_records(task_ids, apply_permission)
      return {} if task_ids.blank?

      preload_associations = args[:search_preload_models] || []
      filtered_tasks = ES_CONTEXT[:search_type].constantize.includes(preload_associations).where(account_id: Account.current.id, id: task_ids)
      filtered_tasks = filtered_tasks.permissible(User.current) if apply_permission
      filtered_tasks = filtered_tasks.order(Arel.sql("FIELD(id, #{task_ids.map(&:to_i).join(',')})")) if task_ids.present?
      resp = Itil::ItTaskBlueprint.render_as_hash(filtered_tasks, view: :table_ui_private, include: args[:blueprint_includes])
      resp_by_id = resp.index_by { |r| r[:id] }
      filtered_tasks.each_with_object({}) { |task, hash| hash[task.id.to_s] = resp_by_id[task.display_id] }
    end

    def fetch_freshrelease_task_records(fr_task_ids)
      return {} if fr_task_ids.blank?
      conditions = { id: fr_task_ids.map { |id| id.split('-').last } }
      params = {selected_columns: [:assigned_to], page: ApiSearchConstants::DEFAULT_PAGE, per_page: ApiSearchConstants::MAX_ITEMS_PER_PAGE}
      fr_tasks_response = load_freshrelease_project_tasks(conditions, params, false)
      Rails.logger.info("fr_tasks_response: #{fr_tasks_response.inspect}")
      all_fr_tasks = fr_tasks_response[:with_due_date] + fr_tasks_response[:without_due_date]
      all_fr_tasks.index_by { |task| task[:search_fr_id].to_s }
    end

    def merge_task_records(original_task_ids, itil_tasks, freshrelease_tasks)
      task_list = itil_tasks.merge(freshrelease_tasks)
      original_task_ids.filter_map { |id| task_list[id.to_s] }
    end

    def log_mismatch_ids(task_ids, filtered_tasks)
      filtered_task_ids = filtered_tasks.keys.map(&:to_i)
      mismatch_ids = task_ids.map(&:to_i) - filtered_task_ids
      mismatch_ids = mismatch_ids.select { |tid| Account.current.itil_tasks.where(id: tid).blank? }
      Rails.logger.info("EsTasksSizeMismatch - acc_id #{Account.current.id}, Filter #{args[:filter_name]}, Page #{search_args[:page]} mismatch task ids are #{mismatch_ids.inspect}")
    end

    def reset_pagy_data(filtered_tasks_size)
      @next = false
      @offset = 0 if filtered_tasks_size == 0
    end

    def transform_es_conditions_to_hash(conditions)
      return {} if conditions.blank?

      conditions.each_with_object({}) do |condition, hash|
        condition_key = condition['condition'].to_sym
        condition_value = condition['value']

        hash[condition_key] = case condition_key
        when :taskable_type
          [convert_taskable_type_to_module_names(condition_value)]
        when :owner_id
          transformed_values = condition_value.split(',').map { |val| (val == MY_TASK_VALUE) ? User.current.id.to_s : val }
          [transformed_values.join(',')]
        else
          Array.wrap(condition_value)
        end
      end
    end

    def convert_taskable_type_to_module_names(taskable_type_value)
      value = Array.wrap(taskable_type_value).first
      (value == '0') ? Task::FilterConstants::TASK_PARENT_MAPPING_ID_BY_MODEL.values : Task::FilterConstants::TASK_PARENT_MAPPING_ID_BY_MODEL[value.to_i]
    end

    def add_fr_query(conditions, transformed_conditions)
      project_ids = load_freshrelease_project_ids.join(',')
      return '' if project_ids.blank?
      base_fql_query = "(entity_type:'fr' AND deleted:false AND parent_id:#{project_ids})"
      build_enhanced_fr_query(conditions, base_fql_query, transformed_conditions)
    end

    def build_enhanced_fr_query(conditions, base_fql_query, transformed_conditions)
      selected_conditions = conditions.select { |condition| ES_FR_SUPPORTED_KEYS.include?(condition['condition'].to_sym) }
      if selected_conditions.present?
        base_fql_query = base_fql_query + " AND " + transform_fields(selected_conditions, 'freshrelease_tasks', false)
        completed_task_filter = my_completed_task_filter?(transformed_conditions)
        base_fql_query = base_fql_query + " AND " + "resolved: true" if completed_task_filter
        base_fql_query = base_fql_query + " AND " + "resolved: false" if due_date_filter_present?(selected_conditions) && !completed_task_filter
      end
      base_fql_query
    end

    def due_date_filter_present?(conditions)
      conditions.any? { |c| c['condition'].to_s == 'due_date' }
    end

    def transform_parent_group_id(field_name, values, field_operator = nil)
      if values.include?('0')
        values.delete('0')
        values.concat(User.current.privileged_groups(CommonConstants::VIEW_PRIVILEGE_MAPPING[parent_module_name.to_sym]))
      end
      transform_filter(field_name, values, field_operator)
    end

    def transform_group_id(field_name, values, field_operator = nil)
      has_null = false
      if from_search_filter && values.include?('-1')
        values.delete('-1')
        has_null = true
      end

      if values.include?('0')
        values.delete('0')
        values.concat(User.current.agent_groups.pluck(:group_id).presence || [-2])
      end

      if has_null
        if values.present?
          other_values_query = transform_filter(field_name, values, field_operator)
          "(#{other_values_query} OR group_id:null)"
        else
          "(group_id:null)"
        end
      else
        transform_filter(field_name, values, field_operator)
      end
    end

    def transform_status(field_name, values, field_operator = nil)
      if values.include?('0')
        values.delete('0')
        parent_mods = parent_module_name ? [parent_module_name] : Task::FilterConstants.parent_mapping_id_by_key.values
        values.concat(parent_mods.each_with_object([]) { |parent, result| result.concat(Task::Status.fetch_unresolved_status_ids(parent)) }).uniq!
      end
      transform_filter(field_name, values, field_operator)
    end

    def transform_ws_id(field_name, values, module_name)
      if values.include?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s)
        values.delete(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s)

        user_workspace_ids = Account.current.workspaces_from_cache.visible.map(&:display_id)

        values.concat(user_workspace_ids)
      else
        values
      end
      "(#{Search::Utils.build_freshquery( { "#{field_name}": values })})" if values.present?
    end

    def transform_taskable_type(field_name, values, field_operator = nil)
      taskable_values = values.dup
      value = taskable_values.pop
      case value
      when '0' # All types - Itil taskable types OR Freshrelease
        itil_models = Task::FilterConstants::TASK_PARENT_MAPPING_ID_BY_MODEL.except(101).values
        to_fql_csv_notation(key: field_name, values: itil_models, enclose_string: true)
      else
        # Other ITIL types (5=Ticket, 6=Change, 7=Problem, 8=Release)
        taskable_values.push(Task::FilterConstants::TASK_PARENT_MAPPING_ID_BY_MODEL[value.to_i])
        transform_filter(field_name, taskable_values, field_operator)
      end
    end

    # due date for task in list view
    def transform_due_date(field_name, values, field_operator = nil)
      queries = []
      values.each do |value|
        task_due_date = Task::ApiTasksContants::DUE_BY_TYPES_KEYS_BY_TOKEN
        case value
          # Overdue
          when task_due_date[:all_due].to_s
            queries << "due_date:<'#{Time.zone.now.utc.iso8601}'"
          # Today
          when task_due_date[:due_today].to_s
            queries << "due_date:>'#{Time.zone.now.beginning_of_day.utc.iso8601}' AND due_date:<'#{Time.zone.now.end_of_day.utc.iso8601}'"
          # Tomorrow
          when task_due_date[:due_tomo].to_s
            queries << "due_date:>'#{Time.zone.now.tomorrow.beginning_of_day.utc.iso8601}' AND due_date:<'#{Time.zone.now.tomorrow.end_of_day.utc.iso8601}'"
          # Next 8 hours
          when task_due_date[:due_next_eight].to_s
            queries << "due_date:>'#{Time.zone.now.utc.iso8601}' AND due_date:<'#{8.hours.from_now.utc.iso8601}'"
          # Upcoming
          when task_due_date[:upcoming].to_s
            queries << "due_date:>'#{Time.zone.now.utc.iso8601}'"
          else
            return "due_date:>'#{Time.zone.parse(value).utc.iso8601}'" unless value.split('-').size.eql?(2)
            start_date, end_date = value.split('-')
            queries << "due_date:>'#{Time.zone.parse(start_date).utc.iso8601}' AND due_date:<'#{Time.zone.parse(end_date).end_of_day.utc.iso8601}'"
        end
      end
      # Freshrelease tasks do not have ola enabled statuses, so we need to return the base query
      base_query = add_or_condition(queries)
      return base_query if @module_name.eql?('freshrelease_tasks')

      ola_enabled_statuses_query = Itil::ItTask.permissible_taskable_types.each_with_object([]) do |mod, result|
        result << "#{to_fql_csv_notation(key: 'status', values: Task::Status.fetch_active_and_ola_enabled_status_ids(mod.demodulize.downcase))} AND taskable_type:'#{mod}'"
      end
      "#{base_query} AND (#{add_or_condition(ola_enabled_statuses_query)})"
    end

    [%w(transform_owner_id owner_id), %w(transform_parent_owner_id parent_owner_id)].deep_freeze.each do |method_name, field|
      define_method method_name do |_field_name, values, field_operator = nil|
        has_null = false
        if values.include?('0')
          values.delete('0')
          values.push(User.current.id)
        end
        if values.include?('-1') && defined?(@from_search_filter) && @from_search_filter
          values.delete('-1')
          has_null = true
        end
        if has_null
          if values.present?
            other_values_query = transform_filter(field, values, field_operator)
            "(#{other_values_query} OR #{field}:null)"
          else
            "(#{field}:null)"
          end
        else
          transform_filter(field, values, field_operator)
        end
      end
    end
  end
end
