# frozen_string_literal: true

module Workspace::FieldMappingHelper
  def self.map_all_fields_workspace(workspace_id, workspace)
    @workspace_id = workspace_id
    @global_workspace = workspace.try(:global_workspace?) ? Account.current : Account.current.global_workspace_from_cache
    ticket_form_fields_mapping
    change_form_fields_mapping
    change_planning_fields_mapping
    problem_form_fields_mapping
    release_form_fields_mapping
    clear_field_caches
  end

  def self.ticket_form_fields_mapping
    field_states = Helpdesk::TicketField::FIELD_STATES.dup
    @global_workspace.ticket_fields.unscope(where: :state).where(state: [field_states[:active], field_states[:inactive]]).each do |field|
      next if field.field_type.eql?('default_workspace')
      Helpdesk::TicketFieldWsMapping.create(position: field.position, field_id: field.id, workspace_id: @workspace_id)
    end
  end

  def self.change_form_fields_mapping
    @global_workspace.change_fields.include_inactive.each do |field|
      next if field.field_type.eql?('default_workspace')
      Itil::CustomFormFieldWsMapping.create(position: field.position, field_id: field.id, workspace_id: @workspace_id)
    end
  end

  def self.change_planning_fields_mapping
    @global_workspace.change_planning_fields.each do |field|
      Itil::CustomFormFieldWsMapping.create(position: field.position, field_id: field.id, workspace_id: @workspace_id)
    end
  end

  def self.problem_form_fields_mapping
    @global_workspace.problem_fields.include_inactive.each do |field|
      next if field.field_type.eql?('default_workspace')
      Itil::CustomFormFieldWsMapping.create(position: field.position, field_id: field.id, workspace_id: @workspace_id)
    end
  end

  def self.release_form_fields_mapping
    @global_workspace.release_fields.include_inactive.each do |field|
      next if field.field_type.eql?('default_workspace')
      Itil::CustomFormFieldWsMapping.create(position: field.position, field_id: field.id, workspace_id: @workspace_id)
    end
  end

  def self.clear_field_caches
    Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    [:problem, :change, :release].each do |mod|
      Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: "Itil::#{mod.capitalize}Field", workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    end
  end
end
