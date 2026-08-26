# frozen_string_literal: true

class ChangeBusinessCalendarPolicyTransformer < TicketBusinessCalendarPolicyTransformer
  def field_type
    :change
  end

  def fields_list
    Workspace.current.all_change_fields_from_cache
  end

  def field_column_name(field)
    field.column_name
  end

  def field_module_type
    :ChangeFieldConfiguration
  end

  def field_choice_module_type
    :ChangePicklistConfiguration
  end
end
