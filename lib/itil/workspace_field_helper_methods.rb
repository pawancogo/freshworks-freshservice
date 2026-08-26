# frozen_string_literal: true
module Itil::WorkspaceFieldHelperMethods
  extend ActiveSupport::Concern

  def position(**options)
    sandbox_cases = !Thread.current[:sandbox_data_migration] && !Thread.current[:account_clone] && !Thread.current[:sandbox_sync] && !Thread.current[:reverse_sync]
    return read_attribute(:position) unless sandbox_cases && ws_field_mappings.present?

    if options[:context].present?
      workspace_context = (options[:context] == Account.current) ? Account.current.global_workspace_from_cache : options[:context]
    else
      workspace_context = Workspace.current
    end

    mapping_field(workspace_context.try(:display_id)).position
  end

  def build_field_mapping(field_details)
    mapping_data = []
    if Workspace.current.try(:global_workspace?) && new_record? # adding a mapping for local fields if field is created in global workspace.
      self.ws_field_mappings.clear
      Account.current.workspaces_from_cache.each do |workspace|
        if workspace.global_workspace?
          position = field_details[:position]
        else
          position = get_max_position(workspace.display_id) + 1
        end
        mapping_data.push({position: position, workspace_id: workspace.display_id })
      end
    elsif new_record? # update mapping position for local workspaces.
      self.ws_field_mappings.clear
      mapping_data.push({position: field_details[:position], workspace_id: Workspace.current.display_id })
    elsif !new_record? # update mapping position
      mapping_data.push({position: field_details[:position], workspace_id: Workspace.current.display_id, id: mapping_field(Workspace.current.display_id).id})
    end
    self.ws_field_mappings_attributes = mapping_data
  end

  private

  def mapping_field(ws_id)
    mapping_hash = ws_field_mappings.index_by(&:workspace_id)
    return mapping_hash[ws_id] if mapping_hash[ws_id].present?
    mapping_hash[Workspace.mode_based_workspace_id] || ws_field_mappings[0]
  end

  def get_max_position(ws_id)
    mapping_class_name = ws_field_mappings.name # field_mapping class_name(Helpdesk::TicketFieldWsMapping) / class_name(Itil::CustomFormFieldWsMapping)
    mapping_cls = ActiveRecord::Base.const_get(mapping_class_name)
    return mapping_cls.where(account_id: account_id, workspace_id: ws_id).maximum(:position).to_i if mapping_class_name.eql?('Helpdesk::TicketFieldWsMapping')
    mapping_cls.joins(:itil_field).where(account_id: account_id, workspace_id: ws_id, itil_custom_form_fields: { type: self.class.name }).maximum(:position).to_i
  end
end
