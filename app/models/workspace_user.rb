# frozen_string_literal: true
class WorkspaceUser < ApplicationRecord
  include FreshidWorkspaceMapping

  self.table_name = 'workspace_users'
  self.primary_key = :id

  belongs_to_account
  belongs_to :workspace, class_name: 'Workspace', primary_key: :display_id
  belongs_to :user, class_name: 'User'

  FRESHID_WORKSPACE_RELATION = Workspace::WORKSPACE_RELATION_BELONGS_TO

  after_commit_for_account :map_user_to_workspace_in_freshid, on: :create, mode: :msp
  after_commit_for_account :unmap_user_from_workspace_in_freshid, on: :destroy, mode: :msp

  after_commit :clear_user_acl_cache, on: [:create, :destroy]
  after_commit :clear_user_acl_cache, on: :update, if: :saved_change_to_workspace_id?

  private

  def clear_user_acl_cache
    user.clear_user_acl_properties_cache
  end
end
