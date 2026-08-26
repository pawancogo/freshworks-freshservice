# frozen_string_literal: true
module Workspace::FieldChoiceHelper
  # changes for admin modules config
  def ws_picklist_values(workspace = Workspace.current)
    return level1_choices
  end
  # ncov
  def choice_mapping_for_ws(workspace)
    choice_mappings.detect { |m| m.workspace_id == workspace&.try(:display_id) }
  end
  # ncov
  def enabled_choice_ids(workspace)
    mapping_data = choice_mapping_for_ws(workspace)
    return mapping_data.present? ? mapping_data.enabled_choices : []
  end

  private

  def collect_nested_enabled_choices
    return unless added_choices && enabled_choices
    other_ws_enabled_choices = []
    curr_ws_enabled_choices = []
    choices = nested_field_all_choices
    choices.each do |choice|
      choice_value = choice.value
      other_ws_enabled_choices << choice.display_id if can_push_choice(added_choices, choice_value, :added)
      curr_ws_enabled_choices << choice.display_id if can_push_choice(enabled_choices, choice_value, :enabled)
      next unless choice.sub_picklist_values.present? && (added_choices[choice_value].present? || enabled_choices[choice_value].present?)
      add_nested_level_choices(other_ws_enabled_choices, curr_ws_enabled_choices, choice.sub_picklist_values, added_choices[choice_value], enabled_choices[choice_value], 2)
    end
    update_ws_mappings(curr_ws_enabled_choices, other_ws_enabled_choices)
  end

  def add_nested_level_choices(other_ws_enabled_choices, curr_ws_enabled_choices, choices, added_nested_choices, enabled_nested_choices, level)
    choices.each do |choice|
      choice_value = choice.value
      other_ws_enabled_choices << choice.display_id if can_push_choice(added_nested_choices, choice_value, :added)
      curr_ws_enabled_choices << choice.display_id if can_push_choice(enabled_nested_choices, choice_value, :enabled)
      next unless level != 3 && choice.item_picklist_values.present? && (added_nested_choices[choice_value].present? || enabled_nested_choices[choice_value].present?)
      add_nested_level_choices(other_ws_enabled_choices, curr_ws_enabled_choices, choice.item_picklist_values, added_nested_choices[choice_value], enabled_nested_choices[choice_value], 3)
    end
  end

  def nested_field_all_choices
    category_field? ? Account.current.category_picklist_values.includes(sub_picklist_values: :item_picklist_values) : picklist_values
  end

  def can_push_choice(choice_list, choice_value, key)
    choice_list&.key?(choice_value) && choice_list[choice_value][key]
  end

  def collect_enabled_choices
    return unless added_choices && enabled_choices
    other_ws_enabled_choices = []
    curr_ws_enabled_choices = []
    choices = status_field? ? module_status_chocies : picklist_values
    key = status_field? ? :status_id : :display_id
    choices.each do |choice|
      choice_value = status_field? ? choice.name : choice.value
      other_ws_enabled_choices << choice.public_send(key) if added_choices.include?(choice_value)
      curr_ws_enabled_choices << choice.public_send(key) if enabled_choices.include?(choice_value)
    end
    update_ws_mappings(curr_ws_enabled_choices, other_ws_enabled_choices)
  end

  def update_ws_mappings(curr_ws_enabled_choices, other_ws_enabled_choices)
    clear_ws_status_cache if status_field?
    create_global_field_mapping(curr_ws_enabled_choices, other_ws_enabled_choices)
    create_mapping_data(curr_ws_enabled_choices, Workspace.current) unless Workspace.current.global_workspace?
  end

  def create_mapping_data(choice_ids, workspace)
    mapping_data = choice_mapping_for_ws(workspace)
    mapping_data.update({enabled_choices: choice_ids}) && return if mapping_data.present?
    mapping_data = choice_mappings.build({enabled_choices: choice_ids, workspace_id: workspace.display_id})
    mapping_data.save
  end

  def create_global_field_choice_mapping
    choice_ids = like_nested_field? ? nested_field_all_picklist_ids : picklist_values.map(&:display_id)
    create_global_field_mapping([], choice_ids)
  end

  def create_global_field_mapping(curr_ws_enabled_choices, other_ws_enabled_choices)
    module_type = instance_of?(Helpdesk::TicketField) ? 'ticket_field' : mod_type
    SidekiqWorker.enqueue(UpdateFieldChoiceMapping, {field_id: id, enabled_choices: other_ws_enabled_choices,  picklist_ids: curr_ws_enabled_choices, mod_type: module_type}) if other_ws_enabled_choices.present?
  end

  def choice_mappings
    (category_field? && !instance_of?(Helpdesk::TicketField)) ? ticket_category_field.field_choice_ws_mappings : field_choice_ws_mappings
  end

  def ticket_category_field
    Account.current.ticket_fields_from_cache.detect { |field| field.field_type.eql?('default_category') }
  end

  def module_status_chocies
    if instance_of?(Helpdesk::TicketField)
      ticket_statuses
    else
      itil_statuses
    end
  end

  def nested_field_all_picklist_ids
    choice_ids = []
    nested_choices_hash.each do |l1|
      choice_ids << l1[:display_id]
      l1[:nested_options].each do |l2|
        choice_ids << l2[:display_id]
        choice_ids << l2[:nested_options].collect { |l3| l3[:display_id] } if l2[:nested_options].present?
        choice_ids.flatten!
      end if l1[:nested_options].present?
    end
    choice_ids
  end

  def clear_ws_status_cache
    module_type = instance_of?(Helpdesk::TicketField) ? 'ticket' : mod_type.gsub('_field', '')
    Workspace.current.public_send("clear_#{module_type}_status_values_from_cache")
  end
end
