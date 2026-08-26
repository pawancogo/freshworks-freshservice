# frozen_string_literal: true
module Pom::PurchaseOrderHelperMethods
  extend ActiveSupport::Concern

  def build_errors(item_errors = nil, meta = {})
    ErrorHelper.format_error(item_errors, meta).flatten
  end

  def build_response(purchase_order, status, http_status, errors = nil)
    http_status[status] ||= true
    purchase_order[:response] = errors ? {id: purchase_order[:data], http_code: status, errors: ErrorHelper.build_error_response(errors) } : {id: purchase_order[:data], http_code: status}
  end
end
