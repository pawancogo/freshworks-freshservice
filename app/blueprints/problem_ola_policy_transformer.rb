# frozen_string_literal: true

class ProblemOlaPolicyTransformer < TicketOlaPolicyTransformer

  def field_type
    :problem
  end

  def fields_list
    if evaluate_on.eql?('problem_task_form')
      Task::TaskFormHelper.active_task_form_fields(Account.current, :problem)
    else
      Workspace.current.all_problem_fields_from_cache
    end
  end

  def field_module_type
    if evaluate_on.eql?('problem_task_form')
      :ProblemTaskFieldConfiguration
    else
      :ProblemFieldConfiguration
    end
  end

  def field_choice_module_type
    if evaluate_on.eql?('release_task_form')
      'Itil::ItTaskFormFieldChoiceConfiguration'.to_sym
    else
      :ProblemPicklistConfiguration
    end
  end

  def field_column_name(field)
    field.column_name
  end
end
