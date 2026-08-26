module Catalog::RequestItemsHelper
	include Catalog::HelperMethods

	def view_path
		"catalog_request_item_path"
	end

	def catalog_items_pagination_url
		"fetch_paginated_items_catalog_request_items_path"		
	end


  # def extract_date_time_fields(item)
  #   { from_date_date: account_date_format(item.from_date, "date"), 
  #     from_date_time: account_date_format(item.from_date, "time"),
  #     to_date_date: account_date_format(item.to_date, "date"),
  #     to_date_time: account_date_format(item.to_date, "time") }
  # end

end
