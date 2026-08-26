# frozen_string_literal: true
module Task
  module TaskServiceHelper
    include Task::BusinessRuleValidationHelper

    private

    def build_response(success:, item:)
      Task::TaskResponse.new(success, item)
    end

    def parent_entity_task_params
      {
        taskable_type: parent_obj.class.name,
        taskable_id: parent_obj.id,
        parent_owner_id: parent_obj.owner_id,
        parent_group_id: parent_obj.group_id,
        parent_status_id: parent_obj.status,
        parent_workspace_id: parent_obj.workspace_id
      }
    end

    def validator_hash(validator_obj = nil)
      if validator_obj
        { validator: validator_obj, valid: validator_obj.valid?(options[:action_name]) }
      else
        { validator: nil, valid: true }
      end
    end

    def params_validation(action)
      @params_validator = Itil::ApiTasksValidation.new(task_params.merge(task_parent_mod: @task_parent_mod), item, options)
      journey_based_validations(options)
      build_validator_response(validator_hash(@params_validator))
    end

    def sanitize_params(action)
      options[:br_validation_excludes] = task_params.delete('br_validation_excludes')
      task_params[:title] = task_params[:title].to_s if task_params[:title]
      sanitize_helper(Itil::ApiChildObjectConstants::Tasks::SANITIZED_KEYS, task_params)
      ParamsHelper.assign_and_clean_params({ custom_fields: :custom_field }, task_params)
      task_params.delete(:add_to_google)
      task_params.delete(:reorder_params)
    end

    def set_manual_ola?
      options[:request_type] == :v2_api && @item.due_date_getting_changed_overriding_ola?(task_params[:due_date])
    end

    def delegator_validation(action)
      validation_record = Task::ApiTasksDelegator.new(@item, {task_parent_mod: @task_parent_mod, action: action, total_tasks: options[:total_tasks]})
      build_validator_response(validator_hash(validation_record))
    end

    def build_validator_response(validator_hsh)
      Task::TaskResponse.new(validator_hsh[:valid], validator_hsh[:validator])
    end

    def sanitize_helper(fields, task_params)
      fields.each do |key, value|
        if task_params[value].present?
          task_params[key] = Helpdesk::HtmlSanitizer.clean(task_params[value])
          #  no need to remove _html from param as we do not have description and description_html separately in task params
        end
      end
    end

    def validate_task_status(modified_node, task_params, parent_obj, task_obj, options)
      status_validator = Task::TaskNodeStatusValidator.new(modified_node, task_params, parent_obj, task_obj, options) if task_params[:status].present?
      build_validator_response(validator_hash(status_validator))
    end

    def dependency_toggled?
      options[:dependency_toggled_off] || (options.key?(:retain_completed_tasks) && parent_obj.task_dependency&.finish_to_start_dependency?)
    end

    def dependency_enabled?
      parent_obj.task_dependency&.finish_to_start_dependency?
    end

    def construct_task_list_required?(task_params, action)
      tasks_count = options[:total_tasks]
      return false if tasks_count > 100 if action == [:update, :create].include?(action)
      return false if tasks_count > 101 if action == :delete # while deleting 101 to 100 stack rank needs to be updated
      (task_params[:reorder_params] || task_params[:stack_rank]).present? || [:create, :delete].include?(action) || dependency_conditions_met?(task_params)
    end

    def dependency_conditions_met?(task_params)
      dependency_toggled? || (dependency_enabled? && !parent_obj.closed? && task_params[:status])
    end

    def journey_based_validations(options)
      return if options[:journey_validator].blank?

      @params_validator.instance_variable_set('@allow_string_param_for_custom_number', true)
    end
  end
end
