module Itil::ProductsHelper
	include Cmdb::ItemsHelper
	FILTER_NAMES = { 
		active: "itil.product.filter.active",
	 	deleted: "itil.product.filter.deleted",
	}.freeze

	def get_warranty product_vendor
	    return "--" if product_vendor.warranty == 0
		text = []
		text << (pluralize(product_vendor.warranty/12, "Yr")) if product_vendor.warranty/12 != 0
		text << (pluralize(product_vendor.warranty%12, "Month")) if product_vendor.warranty%12 != 0
		text.blank? ? "--" : text.join(', ')
	end

	def filter_list
	  filters = FILTER_NAMES.deep_dup
		filters.each do |k, v|
			filters[k] = I18n.t("#{v}")
  	end
	end

	def current_filter
		cookies[:assets_filter] || 'active'
	end

	def current_filter_name
		I18n.t(FILTER_NAMES[current_filter.to_sym])
	end
end
