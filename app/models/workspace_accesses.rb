# frozen_string_literal: true

class WorkspaceAccesses < ApplicationRecord
  self.primary_key = :id

  include ::UtilityConcerns::CentralService

  belongs_to_account

  belongs_to :access, class_name: 'Helpdesk::Access'
  belongs_to :workspace, class_name: 'Workspace', primary_key: :display_id

  central_publishable central_target: :workspace_access, blueprint: WorkspaceAccessBlueprint
end
