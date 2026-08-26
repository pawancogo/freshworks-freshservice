# frozen_string_literal: true
module Va
  module TaskWfExecutionUtil
    def get_task_changes(task)
      reset_task_variables(task)
      task.send(:store_model_changes)
      task.send(:collect_model_changes)
      task_params = construct_task_params(task)
      reset_task_variables(task)
      task_params
    end

    def construct_task_params(task)
      task_params = task.instance_variable_get(:@task_changes_for_workflow)
      task_params = task_params.each_with_object({}) { |(key, val), hsh| hsh[key] = val.last }
      task_params['planned_effort'] = task.minutes_to_duration(task_params['planned_effort'].to_i) if task_params['planned_effort']
      task_field_names = task.custom_field_aliases
      custom_fields = task_params.extract!(*task_field_names)
      task_params[:custom_fields] = custom_fields if custom_fields.present?
      format_date_fields_in_task_params(task_params)
      format_custom_field_in_task_params(task_params, task)
      task_params.deep_symbolize_keys!
    end

    def format_date_fields_in_task_params(task_params)
      date_fields = %w(due_date planned_start_date planned_end_date)
      date_fields.each do |field|
        task_params[field] = Time.zone.parse(task_params[field].iso8601).utc.iso8601 if task_params[field].present?
      end
    end

    def format_custom_field_in_task_params(task_params, task)
      active_fields = Account.current.send("#{task.taskable_type.demodulize.downcase}_task_form").active_custom_fields.index_by(&:name)
      task_params[:custom_fields].each do |field_name, val|
        unless active_fields.include?(field_name.to_s)
          task_params[:custom_fields].delete(field_name)
          next
        end
        field_obj = active_fields[field_name.to_s]
        if val.to_s.blank? || val.to_s.eql?(Enrichment::Constant::NONE)
          task_params[:custom_fields][field_name] = nil
          task.safe_send("#{field_name}=", nil)
        else
          transform_task_field_value(field_obj, task_params, val)
        end
      end
    end

    def transform_task_field_value(field_obj, task_params, val)
      if field_obj.field_type.eql?(:custom_dropdown)
        valid_choices = field_obj.choices.each_with_object({}) { |choice, hsh| hsh[choice.value] = choice.id.to_i }
        task_params[:custom_fields][field_obj.name] = valid_choices[val]
      elsif field_obj.field_type.eql?(:custom_number)
        task_params[:custom_fields][field_obj.name] = val.to_i
      end
    end

    def reset_task_variables(task)
      task.instance_variable_set('@model_changes', nil)
      task.instance_variable_set('@central_changes', nil)
      task.instance_variable_set('@collected_model_changes', nil)
      task.instance_variable_set('@task_changes_for_workflow', nil)
    end

    def save_task(evaluate_on_obj)
      task_params = get_task_changes(evaluate_on_obj)
      result = Task::TaskActionService.call(item: evaluate_on_obj, task_params: task_params, parent_obj: evaluate_on_obj.taskable, action: :update, skip_validation: true)
      if result.success
        evaluate_on_obj.taskable.collect_model_changes_v2
        # resetting actor to nil to get system activities
        evaluate_on_obj.taskable.instance_variable_set(:@actor, nil)
        set_taskable_system_changes(evaluate_on_obj, result) if evaluate_on_obj.taskable_system_changes.present?
        evaluate_on_obj.taskable.safe_send(:push_to_central_v2)
        invoke_bulk_approval_group_creation(evaluate_on_obj.taskable, Current.wf_jid)
        @evaluate_on = result.item
      else
        @error_obj = result.item
      end
    end
    def set_taskable_system_changes(evaluate_on_obj, result)
      update_skipped_fields = result.options[:update_skipped_fields]
      system_changes_list = evaluate_on_obj.taskable_system_changes
      system_changes_list.each do |system_changes|
        if system_changes.dig(:rule, :changes, :update_task)
          update_skipped_fields.each { |field| system_changes[:rule][:changes][:update_task].delete(field) } if update_skipped_fields.present?
          system_changes[:rule][:changes][:update_task].merge!({is_dependent_task: result.item.is_dependent_task, has_dependent_tasks: result.item.has_dependent_tasks}) if evaluate_on_obj.taskable.task_dependency&.finish_to_start_dependency?
        end
        evaluate_on_obj.taskable.system_changes = system_changes
      end
    end
  end
end
