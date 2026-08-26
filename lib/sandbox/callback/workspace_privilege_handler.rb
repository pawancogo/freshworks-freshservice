# frozen_string_literal: true
class Sandbox::Callback::WorkspacePrivilegeHandler
  include Sandbox::Constants
  include Sandbox::Utils

  def perform_pre_sync_callbacks(data, import_mapper_info)
    @import_mapper_info = import_mapper_info
    @id, @operation, @wp_data = get_callback_hash(data, "WorkspacePrivilege")
    send("execute_pre_#{@operation}") if @operation
  end

  def perform_post_sync_callbacks
    send("execute_post_#{@operation}") if @operation
  end

  private

  def current_account
    Account.current
  end

  def get_workspace_privilege
    if @operation.eql?(OPERATION_MODIFIED) || @operation.eql?(OPERATION_DELETED) 
      wp = current_account.workspace_privileges.find_by(id: @id)
    else
      wp = current_account.workspace_privileges.find_by(workspace_id: @wp_data[:workspace_id], user_id: @wp_data[:user_id])
    end
    wp
  end

  # Will be implemented when needed
  def execute_pre_modified
  end

  # Will be implemented when needed
  def execute_post_modified
  end

  # Will be implemented when needed
  def execute_pre_added
  end

  def execute_post_added
    wp = get_workspace_privilege
    return if wp.blank?
    wp.clear_cache
    wp.clear_workspace_agents_cache
  end

  def execute_pre_deleted
    wp = get_workspace_privilege
    return if wp.blank?
    wp.clear_workspace_agents_cache
    wp.clear_user_workspace_association_entities
  end

  # Will be implemented when needed
  def execute_post_deleted
  end
end
