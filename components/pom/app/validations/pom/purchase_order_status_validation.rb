# frozen_string_literal: true

class Pom::PurchaseOrderStatusValidation < ApiValidation
  include Pom::PurchaseOrderHelperMethods
  attr_accessor :status, :ids, :purchase_orders
  validates :ids, required: true, data_type: { rules: Array }, array: {custom_numericality: { only_integer: true, greater_than: 0 } }
  validates :status, required: true, custom_inclusion: { in: Pom::PurchaseOrder::status_ids.keys }

  def initialize(params, purchase_orders, valid_po_ids, http_statuses)
    super(params, nil, false)
    validate_pos(purchase_orders, valid_po_ids, http_statuses)
  end

  def validate_pos(purchase_orders, valid_po_ids, http_statuses)
    purchase_orders.each do |po|
      if !valid_po_ids.include?(po[:data].to_i)
        po[:valid] = false
        build_response(po, ErrorConstants::DEFAULT_HTTP_CODE, http_statuses, build_errors( { id: 'invalid_value' } ) )
      end
    end
  end
end
