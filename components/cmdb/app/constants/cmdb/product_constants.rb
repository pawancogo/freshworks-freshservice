module Cmdb::ProductConstants

	FIELDS = %w(name asset_type_id manufacturer status mode_of_procurement depreciation_type_id description).freeze
	FIELD_MAPPINGS = { ci_type_id: :asset_type_id, acq_mode: :mode_of_procurement, depreciation_id: :depreciation_type_id, description_html: :description }.freeze
	SEARCH_FIELDS = %w(q qf).freeze
	LIST_FIELDS = %w(ci_type_id q exclude_vendor item_type).freeze
	ITEM_TYPE = { permanent: '1', loaner: '2'}.freeze
	LOAD_OBJECT_EXCEPT = %i(list).freeze
	INCLUDE_FIELD = %w(include).freeze
	INCLUDE_OPTION_VENDORS = 'vendors'.freeze
	INCLUDE_OPTIONS = [INCLUDE_OPTION_VENDORS].freeze
	MAX_PRODUCT_VENDORS = 1000.freeze
end
