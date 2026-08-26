# can be cleaned up with deprecation of components/ticket/app/controllers/ticket/ticket_fields_controller.rb
# frozen_string_literal: true
class ApiTicketFieldChoiceExtractor < Blueprinter::Extractor
  API_TICKET_FIELDS = %w(custom_dropdown custom_multi_select_dropdown default_priority default_source nested_field default_category default_agent default_status default_ticket_type default_group).deep_freeze

  def extract(field, object, _local_options, options = {})
    get_ticket_field_choices(object)
  end

  private

  def get_ticket_field_choices(object)
    case object.field_type
    when 'custom_dropdown', 'custom_multi_select_dropdown'
      get_ticket_custom_field_choices(object)
    when 'default_priority'
      Hash[TicketConstants.priority_names]
    when 'default_source'
      Helpdesk::TicketSource.active_sources_key_by_name.invert
    when 'nested_field', 'default_category'
      object.formatted_nested_choices
    when 'default_agent'
      Account.current.agents_details_from_cache.each_with_object({}) do |agent, hsh|
        hsh[agent.name] = agent.id
      end
    else
      get_ticket_default_field_choices(object)
    end
  end

  def get_ticket_custom_field_choices(object)
    case object.field_type
    when 'custom_dropdown'
      object.picklist_values.map(&:value)
    when 'custom_multi_select_dropdown'
      object.picklist_values.each_with_object({}) { |f, hash| hash[f.value] = f.display_id }
    end
  end

  def get_ticket_default_field_choices(object)
    case object.field_type
    when 'default_status'
      Helpdesk::TicketStatus.status_objects_from_cache(Account.current).each_with_object({}) do |status, hsh|
        hsh[status.status_id] = [
          Helpdesk::TicketStatus.translate_status_name(status, 'name'),
          Helpdesk::TicketStatus.translate_status_name(status, 'customer_display_name')
        ]
      end
    when 'default_ticket_type'
      Account.current.ticket_types_from_cache.map(&:value)
    when 'default_group'
      Account.current.groups_from_cache.each_with_object({}) do |group, hsh|
        hsh[group.name] = group.id
      end
    else
      []
    end
  end
end
