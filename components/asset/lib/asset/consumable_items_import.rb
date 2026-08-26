class Asset::ConsumableItemsImport < Asset::ItemsImport

	def validate_item_attributes(ci, fields)
		set_product_vendor_attributes
		set_dept_user_attributes
	end

end
