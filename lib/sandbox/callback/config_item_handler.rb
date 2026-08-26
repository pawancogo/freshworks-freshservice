# frozen_string_literal: true
class Sandbox::Callback::ConfigItemHandler
  include Sandbox::Utils

  def perform_pre_sync_callbacks(data, import_mapper_info)
    @id, @operation, @config_item_data = get_callback_hash(data, CMDB_CONFIG_ITEM_MODEL)
    config_item = get_config_item
    return unless @operation.eql?(OPERATION_ADDED)
    config_item.display_id = nil
    config_item.send(:assign_display_id, column: :display_id, key_proc: Proc.new { "#{$redis_namespace}:#{Redis::RedisKeys.key(:asset_display_id, Account.current.id)}" })
    @config_item_data[:display_id] = config_item.display_id
  end

  def perform_post_sync_callbacks
    send("execute_post_#{@operation}") if @operation
  end

  private

  def current_account
    Account.current
  end

  def get_config_item
    config_item = nil

    if @operation.eql?(OPERATION_MODIFIED)
      config_item = current_account.config_items.find_by(id: @id)
      @config_item_data.each { |column, value| config_item.send(:write_attribute, column, value[1]) }
    else
      config_item = Cmdb::ConfigItem.new
      @config_item_data.each { |column, value| config_item.send(:write_attribute, column, value) }
    end
    config_item
  end

  def execute_post_added
    get_config_item.trigger_post_addition_callbacks
  end

  def execute_post_modified
    get_config_item.trigger_post_modification_callbacks
  end

  def execute_post_deleted
  end
end
