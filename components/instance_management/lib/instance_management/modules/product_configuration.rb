# frozen_string_literal: true

module InstanceManagement
  module Modules
    class ProductConfiguration < InstanceManagement::Core::Configuration
      def scoper
        Account.current.itil_products.includes(:product_vendors)
      end

      def export(model)
        Cmdb::ProductBlueprint.render_as_hash(model, view: :config_export)
      end

      def import(product, api_name, model_hash, import_options = {})
        product ||= scoper.new( api_name: api_name )
        product_vendors = model_hash.delete(:product_vendors)
        product.ci_type_id = resolve(:AssetTypeConfiguration, model_hash.delete(:ci_type_api_name))
        product.depreciation_id = resolve(:AssetDepreciationConfiguration, model_hash.delete(:depreciation_api_name))
        product.assign_attributes(model_hash)
        product.save!
        import_product_vendors(product, product_vendors)
        import_result(:completed, product)
      end

      private

      def import_product_vendors(product, product_vendors)
        product_vendors.each do |product_vendor_hash|
          vendor_id = resolve(:VendorConfiguration, product_vendor_hash.delete(:vendor_api_name))
          product_vendor = product.product_vendors.find_or_initialize_by(vendor_id: vendor_id)
          product_vendor.assign_attributes(product_vendor_hash)
          product_vendor.save!
        end
      end

      def construct_hyperlink(model)
        "/itil/products/#{model.id}"
      end

      def fallback_url(_workspace_id)
        '/itil/products'
      end
    end
  end
end
