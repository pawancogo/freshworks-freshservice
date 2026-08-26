class Sandbox::Callback::VendorHandler
  include Sandbox::Constants
  include Sandbox::Utils

  def perform_pre_sync_callbacks(data, import_mapper_info)
    @import_mapper_info = import_mapper_info
    @id, @operation, @vendor_data = get_callback_hash(data, 'Itil::Vendor')
    send("execute_pre_#{@operation}") if @operation
  end

  def perform_post_sync_callbacks
    send("execute_post_#{@operation}") if @operation
  end

  def perform_post_transaction_callbacks
    vendor = Account.current.itil_vendors.find_by(id: @import_mapper_info&.dig(ITIL_VENDOR_MODEL.to_sym, @id).presence || @id)
    return unless vendor
    if @operation == OPERATION_ADDED
      model_changes = @added_vendor.instance_variable_get(:@model_changes)
    elsif @operation == OPERATION_MODIFIED
      vendor.reload
      model_changes = @modified_vendor.instance_variable_get(:@model_changes)
    end
    vendor.instance_variable_set(:@model_changes, model_changes)
    vendor.trigger_sb_central_changes
  end

  private

  def get_vendor
    if @operation.eql?(OPERATION_MODIFIED)
      vendor = Account.current.itil_vendors.find_by(id: @id)
      @vendor_data.each { |column, value| vendor.safe_send(:write_attribute, column, value[1]) }
    else
      vendor = Account.current.itil_vendors.new
      @vendor_data.each { |column, value| vendor.safe_send(:write_attribute, column, value) }
    end
    vendor
  end

  def execute_pre_added
    @added_vendor = get_vendor
  end

  def execute_post_added
    @added_vendor&.safe_send(:write_attribute, :id, @import_mapper_info[:'Itil::Vendor'][@id])
    @added_vendor&.instance_variable_set(:@_start_transaction_state, { new_record: @added_vendor })
    @added_vendor&.trigger_sb_post_create_callbacks
  end

  def execute_pre_modified
    @modified_vendor = get_vendor
  end

  def execute_post_modified
    @modified_vendor&.instance_variable_set(:@model_changes, @modified_vendor&.changes)
    @modified_vendor&.trigger_sb_post_update_callbacks
  end

  def execute_pre_deleted
    @deleted_vendor = get_vendor
    @deleted_vendor&.instance_variable_set(:@destroyed, true)
  end

  def execute_post_deleted
    @deleted_vendor&.trigger_sb_post_delete_callbacks
  end
end
