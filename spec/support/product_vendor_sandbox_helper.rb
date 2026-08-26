# frozen_string_literal: true
module ProductVendorSandboxHelper
  def productvendor_conflict_hash
    prod_vendor = Account.current.itil_product_vendors.last
    return ["parent,itil/product_vendor,#{prod_vendor.id},name"]
  end

  def productvendor_conflict_data
    prod_vendor = Account.current.itil_product_vendors.last
    return {} unless prod_vendor
    prod_vendor.quantity = prod_vendor.quantity + rand(1..10)
    prod_vendor.save!
  end
end
