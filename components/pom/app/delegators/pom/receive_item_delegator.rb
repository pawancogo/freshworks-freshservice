# frozen_string_literal: true

class Pom::ReceiveItemDelegator < BaseDelegator
  validate :validate_current_status
  validate :validate_item_and_received_quantity

  def initialize(existing_order, line_items, payload_map, actions = [])
    # check_params_set(params[:custom_fields]) if ParamsHelper.hash_like?(params[:custom_fields])
    @existing_order = existing_order
    @line_items = line_items
    @payload = payload_map
    super(existing_order)
  end

  def validate_current_status
    errors.add(@existing_order.display_id.to_s, "Invalid status: Purchase order is not in Ordered/Partially Received status") unless @existing_order.status_code == Pom::PurchaseOrder.status_ids[:ordered] || @existing_order.status_code == Pom::PurchaseOrder.status_ids[:partially_received]
  end

  def validate_item_and_received_quantity
    errors.add("Invalid Req", "Request contains invalid line_item_id ") if (@payload.size - @line_items.length) > 0 || (@line_items.length - @payload.size) > 0
    @line_items.each do |line_item|
      errors.add(line_item.id.to_s, "Invalid received quantity for item") unless (line_item.ordered - (line_item.received || 0)) >= @payload[line_item.id]
    end
  end
end
