# frozen_string_literal: true

class ProblemEventWorkflowTransformer < InstanceManagementTransformer
  include ::InstanceManagement::WorkflowExportConcern

  def module_name
    :problem
  end

  def module_fields_list
    Workspace.current.all_problem_fields_from_cache
  end

  def transform_status_value(field_value)
    status_value = status_values.detect { |status| status.status_id.to_s.eql?(field_value.to_s) }
    construct_dependency(status_value) || field_value
  end

  def field_column_name(field)
    field.column_name
  end

  def field_module_type
    :ProblemFieldConfiguration
  end

  def field_choice_module_type
    :ProblemPicklistConfiguration
  end

  def status_values
    evaluate_on.eql?('associated_tickets') ? Account.current.ticket_statuses : Account.current.problem_statuses
  end
end
