# frozen_string_literal: true
class Sandbox::Callback::LocationHandler

  include Sandbox::Constants
  include Sandbox::Utils

  def perform_pre_sync_callbacks(data, import_mapper_info)
    @import_mapper_info = import_mapper_info
    @id, @operation, @location_data = get_callback_hash(data, "Cmdb::Location")
  end

  def perform_post_sync_callbacks
    send("execute_post_#{@operation}") if @operation
  end

  def perform_post_transaction_callbacks
    location = get_location
    return unless location
    if @operation == OPERATION_ADDED
      model_changes = @added_location.instance_variable_get(:@model_changes)
    elsif @operation == OPERATION_MODIFIED
      location.reload
      model_changes = @modified_location.instance_variable_get(:@model_changes)
    end
    location.instance_variable_set(:@model_changes, model_changes)
    location.trigger_sb_central_changes
  end

  private

  def current_account
    Account.current
  end

  def get_location
    id = @operation.eql?(OPERATION_MODIFIED) ? @id : @import_mapper_info[:'Cmdb::Location'][@id]
    current_account.cmdb_locations.find_by(id: id)
  end

  def execute_post_added
    @added_location = get_location
    @added_location&.trigger_sb_post_create_callbacks
  end


  def execute_post_modified
    @modified_location = get_location
    @modified_location&.trigger_sb_post_update_callbacks
  end


  def execute_post_deleted
    # Can be implemented when needed
  end
end
