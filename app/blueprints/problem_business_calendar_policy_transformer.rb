# frozen_string_literal: true

class ProblemBusinessCalendarPolicyTransformer < TicketBusinessCalendarPolicyTransformer
  def field_type
    :problem
  end

  def fields_list
    Workspace.current.all_problem_fields_from_cache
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
end
