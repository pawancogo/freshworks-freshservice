# frozen_string_literal: true
module Workspace::ChoiceHelper
  # ncov
  def choice_ws_enabled(workspace = Workspace.current, field = nil)
    field ||= choice_field
    return true if workspace.try(:global_workspace?) || !field.global_field?
    mapping_data = ws_enabled_mapping(workspace, field)
    key = (instance_of?(Helpdesk::TicketStatus) || instance_of?(Itil::Status)) ? :status_id : :display_id
    return mapping_data.present? ? mapping_data.enabled_choices.include?(send(key)) : false
  end
  # ncov
  def ws_enabled_mapping(workspace, field)
    field.choice_mapping_for_ws(workspace)
  end

  def virtual_id_supported?
    false
  end

  private

  def build_sub_pl(c_attr)
    c_attr.each_with_index do |sub_choice, index|
      sub_choice.stringify_keys! # added for instance management case.
      picklist_hash = { value: sub_choice['label'], position: index + 1, api_name: sub_choice['api_name'] }
      picklist_hash[:choices] = sub_choice['nested_options'] if sub_choice['nested_options'].present?
      picklist_hash.merge!(virtual_id: sub_choice['virtual_id'], display_id: sub_choice['display_id']) if virtual_id_supported?
      sub_picklist_values.build(picklist_hash)
    end
  end

  def choice_field
    if instance_of?(Helpdesk::TicketStatus)
      ticket_field
    elsif instance_of?(Itil::Status)
      itil_custom_field
    elsif instance_of?(Itil::SharedPicklistValue)
      Account.current.ticket_fields_from_cache.detect { |field| field.field_type.eql?('default_category') }
    else
      pickable
    end
  end
end
