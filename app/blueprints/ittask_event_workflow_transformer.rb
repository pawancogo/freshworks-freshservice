# frozen_string_literal: true

class IttaskEventWorkflowTransformer < InstanceManagementTransformer
  include ::InstanceManagement::WorkflowExportConcern
  attr_accessor :parent_entity

  def transform(result_hash, object, options = {})
    task_parent_id = object.additional_config[:task_parent_id]
    self.parent_entity = Va::TaskWfAutomationDefinition::TASK_PARENT[task_parent_id]
    super
  end

  def module_name
    :task
  end

  def field_column_name(field)
    field.is_a?(Helpdesk::TicketField) ? field.prefered_col_name : field.column_name
  end

  def module_fields_list
    case evaluate_on&.to_sym
    when :ticket, :parent_ticket
      Workspace.current.all_ticket_fields_from_cache
    when :problem, :parent_problem
      Workspace.current.all_problem_fields_from_cache
    when :change, :parent_change
      Workspace.current.all_change_fields_from_cache
    when :release, :parent_release
      Workspace.current.all_release_fields_from_cache
    else
      Task::TaskFormHelper.task_form_fields(Account.current, parent_entity)
    end
  end

  def field_module_type
    case evaluate_on&.to_sym
    when :ticket, :parent_ticket
      :TicketFieldConfiguration
    when :problem, :parent_problem
      :ProblemFieldConfiguration
    when :change, :parent_change
      :ChangeFieldConfiguration
    when :release, :parent_release
      :ReleaseFieldConfiguration
    else
      module_fields_list.first.safe_send(:configuration_name)
    end
  end

  def field_choice_module_type
    case evaluate_on&.to_sym
    when :ticket, :parent_ticket
      :TicketPicklistConfiguration
    when :problem, :parent_problem
      :ProblemPicklistConfiguration
    when :change, :parent_change
      :ChangePicklistConfiguration
    when :release, :parent_release
      :ReleasePicklistConfiguration
    else
      'Itil::ItTaskFormFieldChoiceConfiguration'.to_sym
    end
  end

  def transform_status_value(field_value)
    Rails.logger.info "transform_status_value field_value:: #{field_value}"
    case evaluate_on.to_s
    when 'ticket', 'parent_ticket'
      status = Account.current.ticket_statuses.detect { |status| status.status_id.to_s.eql?(field_value.to_s) }
      construct_dependency(status, field_value, :TicketStatusChoiceConfiguration)
    when 'problem', 'parent_problem'
      status_value = Account.current.problem_statuses.detect { |status| status.status_id.to_s.eql?(field_value.to_s) }
      construct_dependency(status_value) || field_value
    when 'change', 'parent_change'
      status_value = Account.current.change_statuses.detect { |status| status.status_id.to_s.eql?(field_value.to_s) }
      construct_dependency(status_value) || field_value
    when 'release', 'parent_release'
      status_value = Account.current.release_statuses.detect { |status| status.status_id.to_s.eql?(field_value.to_s) }
      construct_dependency(status_value) || field_value
    else
      status_field = module_fields_list.detect { |field| field.name.eql?('status') }
      construct_dependency(status_field)
      status_ch = status_field.choices.find { |choice| choice.id.eql?(field_value.to_s) }
      status_ch&.api_name || field_value
    end
  end

  def transform_field_value(field_value, field_name)
    return super unless evaluate_on.eql?('task')
    field = module_fields_list.detect { |field| field.api_name.eql?(field_name.to_s) }
    return field_value unless field && field.field_type.to_sym.eql?(:custom_dropdown)
    field_ch = field.choices.find { |choice| choice.id.eql?(field_value) }
    field_ch&.api_name || InstanceManagement::Constants::NEGATIVE_ONE
  end

  def transform_value_to_api_name(field_value, field_name, entity_field)
    return super unless evaluate_on.eql?('task')
    task_field = module_fields_list.find { |field| field.api_name.eql?(field_name.to_s) }
    field_name = task_field.name.to_sym if task_field.present? && task_field.name.in?(%w(group_id owner_id status))
    super(field_value, field_name, entity_field)
  end
end
