# frozen_string_literal: true

class ChangeEventWorkflowTransformer < InstanceManagementTransformer
  include ::InstanceManagement::WorkflowExportConcern

  def module_name
    :change
  end

  def module_fields_list
    Workspace.current.all_change_fields_from_cache
  end

  def transform_status_value(field_value)
    status_value = status_values.detect { |status| status.status_id.to_s.eql?(field_value.to_s) }
    construct_dependency(status_value, field_value, status_field_configuration)
  end

  def transform_event_field_name(field_name, transform_name)
    if transform_name
      model = fields_list.detect { |field| field_column_name(field).eql?(field_name) }
      model.blank? && (return ::InstanceManagement::Utils.apply_not_transformed_mark(field_name))
      construct_dependency(model)
    else
      if field_name == 'change_type'
        model = fields_list.detect { |field| field.name.eql?(field_name) }
        construct_dependency(model, field_name, field_module_type)
      end
      ::InstanceManagement::Utils.apply_not_transformed_mark(field_name)
    end
  end

  def field_column_name(field)
    return field.name if customizable_default_field(field.name)
    field.column_name
  end

  def field_module_type
    user_fields? ? :UserFieldConfiguration : :ChangeFieldConfiguration
  end

  def field_choice_module_type
    user_fields? ? :ContactFieldChoiceConfiguration : :ChangePicklistConfiguration
  end

  def status_values
    case evaluate_on.to_s
    when 'associated_tickets'
      Account.current.ticket_statuses
    when 'associated_problems'
      Account.current.problem_statuses
    else
      Account.current.change_statuses
    end
  end

  def status_field_configuration
    case evaluate_on.to_s
    when 'associated_tickets'
      :TicketStatusChoiceConfiguration
    when 'associated_problems'
      :ProblemFieldStatusConfiguration
    else
      :ChangeFieldStatusConfiguration
    end
  end
end
