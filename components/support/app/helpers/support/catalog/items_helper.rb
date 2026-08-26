module Support::Catalog::ItemsHelper
	include Catalog::HelperMethods

	def view_path
		"support_catalog_item_path"
	end

	def catalog_items_pagination_url
		"fetch_paginated_items_support_catalog_items_path"		
	end

	def namespace
		:support
	end
end