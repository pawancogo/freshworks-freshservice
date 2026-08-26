class Itil::ProductVendor < ApplicationRecord

    include ::InstanceManagementConcerns::SandboxConcern

	self.table_name = "itil_product_vendors"

	belongs_to_account

	belongs_to :product, :class_name => "Itil::Product"
	belongs_to :vendor, :class_name => "Itil::Vendor"

	attr_writer :warranty_years, :warranty_months

    before_save :form_warranty

    before_destroy :check_for_ci

    before_validation :convert_quantity

    after_commit :update_dependency_im_configuration, on: [:create, :update]

    validates_presence_of :price, :product_id, :vendor_id

    validates_numericality_of :price

    validates_numericality_of :quantity, :only_integer => true
    validates_numericality_of :warranty, :only_integer => true, :allow_nil => true

    handle_sandbox_operation parent_module: 'itil/product', parent_column: :product_id

    def form_warranty
    	self.warranty = (@warranty_years.to_i * 12) + @warranty_months.to_i if !@warranty_years.nil? && !@warranty_months.nil?
    end

    def product_name
    	product.name
    end

    def vendor_name
    	vendor.name
    end

    def convert_quantity
        self.quantity = 1 if quantity.blank? or  quantity < 1
    end

    def check_for_ci
        product_column = Cmdb::CiLevel_0Field.product_field
        vendor_column = Cmdb::CiLevel_0Field.vendor_field
        root_ref_id = account.ci_types.find_from_cache({id: product.category_id}, true).ref_id
        ci = account.ci_level_0_fields.where(:roots_ref_id => root_ref_id, :"#{product_column}" => product_id, :"#{vendor_column}" => vendor_id).first
        errors.add(:base, I18n.t(Asset::CiTypeToAssetType.ci_type_to_asset_type('itil.product_vendor.ci_issue'))) and return false if ci
    end

    def update_dependency_im_configuration
        product.populate_configuration
    end
end
