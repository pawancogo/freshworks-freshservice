# frozen_string_literal: true
module Cmdb
  class ProductVendorBlueprint < ApplicationBlueprint
    view :config_export do
      fields :price, :warranty, :quantity
      field :vendor_api_name do |obj|
        obj.vendor.api_name
      end
    end
  end
end
