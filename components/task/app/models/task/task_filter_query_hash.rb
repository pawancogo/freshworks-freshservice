# frozen_string_literal: true
module Task
  class TaskFilterQueryHash < CustomFilterQueryHash
    private

    def transform
      load_task_specific_custom_fields if system_format?
      super
    end

    def transform_query(query)
      result = query.slice('condition', 'operator', 'ff_name', 'value', 'type', 'datasource')
      result['value'] = transform_value(query)
      result.merge!(transform_condition(query))
      result
    end

    def transform_condition(query)
      if system_format?
        condition_to_system_format(query)
      else
        { 'condition' => query['type'].eql?('custom_field') ? query['ff_name'] : query['condition'] }
      end
    end

    def condition_to_system_format(query)
      if query['type'] == 'custom_field'
        ff_name = "#{query['condition']}"
        {
        'condition' => task_custom_field_table(ff_name),
        'ff_name' => ff_name,
        'type' => 'custom_field'
        }
      else
        { 'ff_name' => 'default', 'condition' => query['condition'], 'type' => 'default' }
      end
    end

    def task_custom_field_table(fld_name)
      "itil_task_field_data.#{field_column_name(fld_name)}"
    end

    def field_column_name(fld_name)
      field_with_column_data = instance_variable_get("@#{taskable_type_form}_fields") || {}
      field_with_column_data[fld_name]
    end

    def load_task_specific_custom_fields
      # For all Parent entity tasks/Project tasks, custom fields won't be loaded
      return unless taskable_type_form
      load_task_fields
    end

    def load_task_fields
      return if instance_variable_get("@#{taskable_type_form}_fields").present?
      tsk_form_fields = Account.current.task_fields_from_cache(FormService::Constants::TASK_MODULE_ID_MAPPING[@task_parent_mod_id])
      instance_variable_set("@#{taskable_type_form}_fields", tsk_form_fields.map { |x| [x.name, x.column_name] }.to_h)
    end

    def taskable_type_form
      @task_parent_mod_id ||= query_hash.detect { |x| x['condition'].eql?('taskable_type') }['value'].first.to_i
      FormService::Constants::FORM_MODULES.key(@task_parent_mod_id)
    end

    def transform_value(query)
      return transform_datetime_field(query) if date_time_field?(query)
      system_format? ? transform_value_to_system(query) : transform_value_to_presentable(query)
    end

    def date_time_field?(query)
      return if query['operator'] != Task::FilterConstants::TIME_RANGE_SUPPORTED_OPERATOR
      if custom_field?(query)
        column_name = (system_format? ? field_column_name(query['condition']) : field_column_name(query['ff_name']))
        column_name.present? && column_name.include?('gf_date')
      else
        Task::FilterConstants::TIME_RANGE_SUPPORTED_DEFAULT_FIELDS.include?(query['condition'])
      end
    end

    def transform_datetime_field(query)
      if system_format?
        ParamsHelper.hash_like?(query['value']) ? date_range_format(query) : query['value']
      else
        return query['value'] unless query['value'].include?(' - ')
        from, to = query['value'].split(' - ')
        { from: format_time(from), to: format_time(to) }
      end
    end

    def date_range_format(query)
      "#{format_time(query['value']['from'])} - #{format_time(query['value']['to'])}"
    end

    def format_time(time)
      time = Time.zone.parse(time)
      system_format? ? time.strftime('%d %b %Y') : time.iso8601
    end

    def transform_value_to_system(query)
      transform_workspace_id(query) if Account.current.msp_ws_multi_select?
      val = query['value']
      val = val.map { |h| h['id'] } if autocomplete_field?(query)
      val.is_a?(Array) ? val.join(',') : val
    end

    def transform_value_to_presentable(query)
      construct_meta(query) if autocomplete_field?(query)
      val = query['value']
      val = val.is_a?(String) ? val.split(',') : Array(val) if Task::FilterConstants::ARRAY_SUPPORTED_OPERATORS.include?(query['operator'])
      val
    end

    def custom_field?(query)
      query['type'].eql?('custom_field')
    end

    def parent_subject_field?(query)
      query['condition'].eql?('taskable_id')
    end

    def autocomplete_field?(query)
      Task::FilterConstants.autocomplete_fields.include?(query['condition'])
    end

    # Construct meta for autocomplete fields
    # @param [Hash] query
    # @return [Hash]
    def construct_meta(query)
      values = query['value'].to_s.split(',')
      meta[query['condition']] = safe_send("#{query['condition']}_meta", values)
    end

    # Construct meta for taskable_id field
    # @param [Array] values
    # @return [Array]
    def taskable_id_meta(values)
      taskable_type = query_hash.detect { |x| x['condition'].eql?('taskable_type') }['value'].to_i
      model_class_name = Task::FilterConstants.parent_mapping_id_by_model[taskable_type]
      return [] unless model_class_name

      klass = model_class_name.constantize
      records = klass.where(id: values, account_id: Account.current.id).limit(Task::FilterConstants::AUTOCOMPLETE_LIMIT)
      klass.blueprint.render_as_hash(records, view: :parent_autocomplete)
    end

    def transform_workspace_id(query)
      return unless Task::FilterConstants::TASK_FILTERING_WORKSPACE_FIELDS.include?(query['condition'].to_sym) && (query['value'].is_a?(String) || query['value'].is_a?(Integer) || query['value'].is_a?(Array))
      return if query['value'].is_a?(Array) && query['value'].any? { |val| val.is_a?(Hash) || val.is_a?(ActionController::Parameters) }
      Rails.logger.info "[TASK FILTER QUERY HASH]Transforming workspace id to new format: #{query['value']}"
      query['operator'] = 'is_in'
      query['value'] = query['value'].is_a?(Array) ? query['value'] : query['value'].to_s.split(',')
      query['value'] = query['value'].each_with_object([]) { |val, arr| arr << { 'id' => val } }
    end

    # Construct meta for workspace_id field
    # @param [Array] values
    # @return [Array]
    def workspace_id_meta(values)
      values = values.map(&:to_i)
      values &= permissible_workspace_ids if Account.current.msp_client_acl?
      WorkspaceBlueprint.render_as_hash(Account.current.workspaces_from_cache.where(display_id: values).limit(Task::FilterConstants::AUTOCOMPLETE_LIMIT), view: :autocomplete)
    end
    alias_method :parent_workspace_id_meta, :workspace_id_meta

    def permissible_workspace_ids
      @permissible_workspace_ids ||= User.current.user_workspaces(:manage_tickets).map(&:display_id)
    end
  end
end
