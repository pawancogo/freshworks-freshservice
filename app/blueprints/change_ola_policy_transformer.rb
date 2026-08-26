# frozen_string_literal: true

class ChangeOlaPolicyTransformer < TicketOlaPolicyTransformer

  def field_type
    :change
  end

  def fields_list
    if evaluate_on.eql?('change_task_form')
      Task::TaskFormHelper.active_task_form_fields(Account.current, :change)
    else
      Workspace.current.all_change_fields_from_cache
    end
  end

  def field_module_type
    if evaluate_on.eql?('change_task_form')
      :ChangeTaskFieldConfiguration
    else
      :ChangeFieldConfiguration
    end
  end

  def field_choice_module_type
    if evaluate_on.eql?('change_task_form')
      'Itil::ItTaskFormFieldChoiceConfiguration'.to_sym
    else
      :ChangePicklistConfiguration
    end
  end

  def field_column_name(field)
    field.column_name
  end
end
