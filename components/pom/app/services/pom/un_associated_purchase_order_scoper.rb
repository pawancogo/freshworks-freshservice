# frozen_string_literal: true
class Pom::UnAssociatedPurchaseOrderScoper < ApplicationService
  attr_reader :module_type, :module_display_id

  def initialize(args)
    @module_type = args[:module_type]
    @module_display_id = args[:display_id]
    @page = args[:page] || ApiConstants::DEFAULT_PAGINATE_OPTIONS[:page]
    @per_page = args[:per_page] || ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page]
  end

  def call
    item_id = record_by_display_id
    return unless item_id
    query_unassociated_pos(item_id)
  end

  private

  def record_by_display_id
    module_name.find_by(display_id: module_display_id)&.id
  end

  def module_name
    case module_type
    when :ticket
      Helpdesk::Ticket
    when :asset
      Cmdb::ConfigItem
    when :contract
      Cmdb::Contract
    else
    end
  end

  def query_unassociated_pos(item_id)
    Pom::PurchaseOrder.joins("left join purchase_order_associations on purchase_orders.account_id = purchase_order_associations.account_id AND purchase_orders.id = purchase_order_associations.purchase_order_id AND purchase_order_associations.item_id = #{item_id} AND purchase_order_associations.module_id = #{Pom::PurchaseOrderAssociation::MODULE_TYPES[module_type]}").permissible(current_user).where('purchase_order_associations.purchase_order_id is null').paginate(page: @page, per_page: @per_page)
  end
end
