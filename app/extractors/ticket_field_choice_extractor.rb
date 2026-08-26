# frozen_string_literal: true
class TicketFieldChoiceExtractor < Blueprinter::Extractor
  # Defining this class to handle choices manipulation in blueprinter level instead of polluting the model.
  def extract(field, object, _local_options, options = {})
    if !Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(object.field_type)
      get_choices(object)
    elsif object.category_field?
      Itil::SharedPicklistValueBlueprint.render_as_hash(Account.current.category_field_choices([:sub_picklist_values]), view: :choices)
    else
      # As we are not storing the deleted nested fields and it's picklist values in the cache so in that case we just return it's choices as empty array.
      ::Ticket::PicklistValueBlueprint.render_as_hash(custom_nested_field_choices[object.id] || [], view: :choices_with_nested_values)
    end
  end

  private

  # rubocop:disable Metrics/CyclomaticComplexity
  # rubocop:disable Metrics/AbcSize
  def get_choices(object)
    api_translate = Current.api_translate?
    case object.field_type
    when 'default_priority' then
      TicketConstants.api_priority_list(api_translate).collect { |option| {id: option[:id], value: option[:value] } }
    when 'default_urgency' then
      TicketConstants.api_urgency_list(api_translate).collect { |option| {id: option[:id], value: option[:value] } }
    when 'default_impact' then
      TicketConstants.api_impact_list(api_translate).collect { |option| {id: option[:id], value: option[:value] } }
    when 'default_source' then
      Helpdesk::TicketSource.all_sources(api_translate)
    when 'default_status' then
      Helpdesk::TicketStatus.status_names_by_id_value(api_translate, Current.private_api?)
    when 'default_ticket_type' then
      ::Ticket::PicklistValueBlueprint.render_as_hash(current_context.ticket_types_from_cache, view: :choices)
    when 'custom_dropdown' then
      # As we are not storing the deleted dropdown fields and it's picklist values in the cache so in that case we just return it's choices as empty array.
      ::Ticket::PicklistValueBlueprint.render_as_hash(custom_dropdown_choices[object.id] || [], view: :choices_with_display_id)
    when 'custom_multi_select_dropdown' then
      # As we are not storing the deleted multi select dropdown fields and it's picklist values in the cache so in that case we just return it's choices as empty array.
      ::Ticket::PicklistValueBlueprint.render_as_hash(current_context.ticket_multi_select_fields_from_cache[object.name]&.picklist_values || [], view: :multiselect_dropdown)
    when 'default_department' then
      Account.current.department_search_enabled? ? [] : Itil::DepartmentBlueprint.render_as_hash(Account.current.departments, view: :choices)
    when 'default_workspace' then
      ::WorkspaceBlueprint.render_as_hash(Account.current.workspaces_from_cache.order_by('position', 'asc'), view: :private_api)
    else
      []
    end
  end
  # rubocop:enable Metrics/AbcSize
  # rubocop:enable Metrics/CyclomaticComplexity

  def custom_dropdown_choices
    @custom_dropdown_choices ||= current_context.custom_dropdown_fields_from_cache.each_with_object({}) do |f, h|
      h[f.id] = f.level1_choices
    end
  end

  def custom_nested_field_choices
    @custom_nested_field_choices ||= current_context.nested_fields_from_cache.each_with_object({}) do |f, h|
      h[f.id] = f.level1_choices
    end
  end

  def current_context
    @current_context ||= begin
      Workspace.current || Account.current.workspaces_from_cache_by_display_ids[Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]
    end
  end
end
