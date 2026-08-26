# frozen_string_literal: true

class TicketEventWorkflowTransformer < InstanceManagementTransformer
  include ::InstanceManagement::WorkflowExportConcern

  def module_name
    :ticket
  end

  def module_fields_list
    Workspace.current.all_ticket_fields_from_cache
  end

  def field_module_type
    user_fields? ? :UserFieldConfiguration : :TicketFieldConfiguration
  end

  def field_choice_module_type
    user_fields? ? :ContactFieldChoiceConfiguration : :TicketPicklistConfiguration
  end
end
