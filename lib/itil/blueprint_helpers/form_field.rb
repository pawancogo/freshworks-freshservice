# frozen_string_literal: true
module Itil::BlueprintHelpers::FormField
  def choices(obj, options)
    field_type = obj.field_type
    return WorkspaceBlueprint.render_as_hash(Account.current.workspaces.all_workspaces.order_by('position', 'asc'), view: :private_api) if field_type.eql?('default_workspace')
    return WorkspaceBlueprint.render_as_hash(Account.current.workspaces.all_workspaces, view: :private_api) if field_type.eql?('default_workspace')
    return Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field_type) ? obj.api_translated_nested_choices(options[:unescape_html]) : obj.api_choices(true, options[:unescape_html]) unless options[:array_format]
    if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field_type)
      obj.translated_nested_choices
    elsif field_type.eql? 'default_department'
      Itil::Department.get_departments.collect { |dept| { id: dept[0], value: dept[1] } }
    else
      obj.choices_hash(true, workspace: options[:workspace]).collect { |key, value| { id: key, value: value } }
    end
  end
end
