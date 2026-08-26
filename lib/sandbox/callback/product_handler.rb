# frozen_string_literal: true
class Sandbox::Callback::ProductHandler
  include Sandbox::Constants
  include Sandbox::Utils

  def perform_pre_sync_callbacks(data, import_mapper_info)
    @import_mapper_info = import_mapper_info
    @id, @operation, @product_data = get_callback_hash(data, 'Itil::Product')
    send("execute_pre_#{@operation}") if @operation
  end

  def perform_post_sync_callbacks
    send("execute_post_#{@operation}") if @operation
  end

  def perform_post_transaction_callbacks
    product = Account.current.itil_products.find_by(id: @import_mapper_info&.dig(ITIL_PRODUCT_MODEL.to_sym, @id).presence || @id)
    return unless product
    if @operation == OPERATION_ADDED
      model_changes = @added_product.instance_variable_get(:@model_changes)
    elsif @operation == OPERATION_MODIFIED
      product.reload
      model_changes = @modified_product.instance_variable_get(:@model_changes)
    end
    product.instance_variable_set(:@model_changes, model_changes)
    product.trigger_sb_central_changes
  end

  private

  def get_product
    if @operation.eql?(OPERATION_MODIFIED)
      product = Account.current.itil_products.find_by(id: @id)
      @product_data.each { |column, value| product.safe_send(:write_attribute, column, value[1]) }
    else
      product = Account.current.itil_products.new
      @product_data.each { |column, value| product.safe_send(:write_attribute, column, value) }
    end
    product
  end

  def execute_pre_added
    @added_product = get_product
  end

  def execute_post_added
    @added_product&.safe_send(:write_attribute, :id, @import_mapper_info[:'Itil::Product'][@id])
    @added_product&.instance_variable_set(:@_start_transaction_state, { new_record: @added_product })
    @added_product&.trigger_sb_post_create_callbacks
  end

  def execute_pre_modified
    @modified_product = get_product
  end

  def execute_post_modified
    @modified_product&.instance_variable_set(:@model_changes, @modified_product&.changes)
    @modified_product&.trigger_sb_post_update_callbacks
  end

  def execute_pre_deleted
    @deleted_product = get_product
    @deleted_product&.instance_variable_set(:@destroyed, true)
  end

  def execute_post_deleted
    @deleted_product&.trigger_sb_post_delete_callbacks
  end
end
