# frozen_string_literal: true

class ReleaseOlaPolicyTransformer < TicketOlaPolicyTransformer

  def field_type
    :release
  end

  def fields_list
    if evaluate_on.eql?('release_task_form')
      Task::TaskFormHelper.active_task_form_fields(Account.current, :release)
    else
      Workspace.current.all_release_fields_from_cache
    end
  end

  def field_module_type
    if evaluate_on.eql?('release_task_form')
      :ReleaseTaskFieldConfiguration
    else
      :ReleaseFieldConfiguration
    end
  end

  def field_choice_module_type
    if evaluate_on.eql?('release_task_form')
      'Itil::ItTaskFormFieldChoiceConfiguration'.to_sym
    else
      :ReleasePicklistConfiguration
    end
  end

  def field_column_name(field)
    field.column_name
  end
end
