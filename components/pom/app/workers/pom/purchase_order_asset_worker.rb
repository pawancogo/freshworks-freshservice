# frozen_string_literal: true
class Pom::PurchaseOrderAssetWorker < BaseWorker
  include Itil::RedisKeys
  include Itil::OthersRedis
  sidekiq_options queue: :purchase_order_add_asset

  def perform(args)
    @account = Account.current
    @account.all_users.find(args[:user_id]).make_current
    @asset_created = 0
    begin
      args[:assets].each do |asset|
        create_and_associate(asset, args)
      end
      update_po_item(args)
    rescue => error
      handle_error(error)
    end
  ensure
    remove_others_redis_key(Redis::RedisKeys.multi_key(:po_assets, @account.id, "#{args[:po_id]}:#{args[:assets][0]['level_field_attributes']["product_#{@account.ci_types.hardware.id}"]}"))
  end

  private

  def create_and_associate(asset, args)
    item = @account.config_items.build(asset)
    ActiveRecord::Base.transaction do
      item.save!
      associate_with_po(args[:po_id], item.id)
      @asset_created += 1
    end
  end

  def update_po_item(args)
    item = Account.current.purchase_orders.find(args[:po_id]).items.where('item_type_id = 1 and item_id = ?', args[:assets][0]['level_field_attributes']["product_#{@account.ci_types.hardware.id}"])[0]
    item.update!(added_to_inventory: item.added_to_inventory + args[:assets].length) if @asset_created == args[:assets].length
  end

  def handle_error(error)
    NewRelic::Agent.notice_error(error)
    Rails.logger.debug("Error while adding inventory from purchase order Exception: #{error.class} Exception Message: #{error.message}")
  end

  def associate_with_po(po_id, item)
    po_asset = {
        module_id: Pom::PurchaseOrderAssociation::MODULE_TYPES[:asset],
     purchase_order_id: po_id,
     item_id: item}
    Pom::PurchaseOrderAssociation.create!(po_asset)
  end
end
