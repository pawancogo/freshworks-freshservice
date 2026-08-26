# frozen_string_literal: true

class TicketBusinessRuleTransformer < InstanceManagementTransformer
  include ::InstanceManagement::BusinessRuleExportConcern

  def field_type(_type = nil)
    :ticket
  end

  def fields_list
    Workspace.current.all_ticket_fields_from_cache
  end

  def fields_based_on_type(field_type = :ticket)
    field_type.eql?(:current_user) ? Account.current.contact_form.contact_fields_from_cache : Workspace.current.all_ticket_fields_from_cache
  end

  def field_module_type(field_type = :ticket)
    if [:current_user, :requester, :requested_for].include?(field_type.to_sym)
      :UserFieldConfiguration
    else
      :TicketFieldConfiguration
    end
  end

  def field_choice_module_type
    :TicketPicklistConfiguration
  end

  def nested_choice_module_type
    (nested_choice_type.present? && nested_choice_type.eql?('category')) ? 'ItilSharedPicklistConfiguration' : 'TicketPicklistConfiguration'
  end

  def transform_source_value(field_value)
    source = Workspace.current.ticket_sources_from_cache.detect { |source| source.choice_id.eql?(field_value.to_i) }
    construct_dependency(source, field_value, :TicketSourceChoiceConfiguration)
  end

  def transform_status_value(field_value)
    status = Account.current.ticket_statuses.detect { |status| status.status_id.eql?(field_value.to_i) }
    construct_dependency(status, field_value, :TicketStatusChoiceConfiguration)
  end
end
