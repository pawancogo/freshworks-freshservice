# frozen_string_literal: true
class Sandbox::Callback::RoleHandler

  include Sandbox::Constants
  include Sandbox::Utils

  def perform_pre_sync_callbacks(data, import_mapper_info)
    @import_mapper_info = import_mapper_info
    @id, @operation, @role_data = get_callback_hash(data, "Role")
    send("execute_pre_#{@operation}") if @operation
  end

  def perform_post_sync_callbacks
  end

  private

  def current_account
    Account.current
  end

  def get_role
    if @operation.eql?(OPERATION_ADDED)
      role = current_account.roles.new
      @role_data.each {|column, value| role.send(:write_attribute, column, value) }
    else
      role = current_account.roles.where(id: @id).first
      @role_data.each { |column, value| role.send(:write_attribute, column, value[1]) } if @operation.eql?(OPERATION_MODIFIED)
    end
    role
  end

  def execute_pre_added
  end

  def execute_pre_modified
    get_role.trigger_sb_pre_update_callbacks
  end

  def execute_pre_deleted
    get_role.trigger_sb_pre_delete_callbacks
  end

end