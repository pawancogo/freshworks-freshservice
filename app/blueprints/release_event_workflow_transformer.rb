# frozen_string_literal: true

class ReleaseEventWorkflowTransformer < InstanceManagementTransformer
  include ::InstanceManagement::WorkflowExportConcern

  def module_name
    :release
  end

  def module_fields_list
    Workspace.current.all_release_fields_from_cache
  end

  def transform_status_value(field_value)
    status_value = status_values.detect { |status| status.status_id.to_s.eql?(field_value.to_s) }
    construct_dependency(status_value) || field_value
  end

  def field_column_name(field)
    field.column_name
  end

  def field_module_type
    :ReleaseFieldConfiguration
  end

  def field_choice_module_type
    :ReleasePicklistConfiguration
  end

  def status_values
    evaluate_on.eql?('associated_changes') ? Account.current.change_statuses : Account.current.release_statuses
  end
end
