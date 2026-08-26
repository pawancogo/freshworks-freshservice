# frozen_string_literal: true
module Workspace::NonArchivedScope
  extend ActiveSupport::Concern
  included do

    scope :from_non_archived_workspaces, -> {
      joins(:workspace).where('workspaces.state != ?', Workspace::WORKSPACE_STATE[:archived])
    }

    scope :exclude_archived_ws, ->(association = nil) do
      # :all will take current scope if applicable else default scope
      archived_ws_ids = Account.current.archived_ws_ids_from_cache
      return all if archived_ws_ids.blank?

      ws_ids = Account.current.workspaces_from_cache_by_display_ids.keys

      # Do not use this scope in associations because there's issue during build_record method called during obj.new or obj.build where in rails 5 and 4 we have differences
      # like how scopes are evaluated in rails 5, the scope is applied automatically to all association queries by default, including new records when record changed is not present
      # Eg: account.tickets.new is called for primary workspace since default value of workspace id is 2 record.changed? doesnt return workspace_id in array, which results in
      # Applying this current scope where causes issues during create, likewise for other models as well
      association ? joins(association[:join_table]).where("#{association[:association_name]}.workspace_id in (?)", ws_ids) : where(workspace_id: ws_ids)
    end

    scope :exclude_archived_inactive_ws, ->(association = nil) do
      # Early return if no filtering needed
      archived_ws_ids = Account.current.archived_ws_ids_from_cache
      inactive_ws_ids = Account.current.inactive_ws_ids_from_cache
      return all if archived_ws_ids.blank? && inactive_ws_ids.blank?

      # Get all workspace IDs excluding archived ones
      all_ws_ids = Account.current.workspaces_from_cache_by_display_ids.keys

      # Exclude the inactive workspace IDs
      ws_ids = all_ws_ids - inactive_ws_ids

      # Do not use this scope in associations because there's issue during build_record method called during obj.new or obj.build where in rails 5 and 4 we have differences
      # like how scopes are evaluated in rails 5, the scope is applied automatically to all association queries by default, including new records when record changed is not present
      # Eg: account.tickets.new is called for primary workspace since default value of workspace id is 2 record.changed? doesnt return workspace_id in array, which results in
      # Applying this current scope where causes issues during create, likewise for other models as well
      association ? joins(association[:join_table]).where("#{association[:association_name]}.workspace_id in (?)", ws_ids) : where(workspace_id: ws_ids)
    end
  end

  def from_non_archived_ws
    workspace.archived? ? nil : self
  end
end
