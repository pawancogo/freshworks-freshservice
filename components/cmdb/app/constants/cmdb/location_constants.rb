# frozen_string_literal: true
module Cmdb::LocationConstants
	ADDRESS_FIELDS = %w( address1 address2 country state city zip )
	FIELD_MAPPINGS = { parent_id: :parent_location_id, address_attributes: :address}
	ADDRESS_FIELD_MAPPINGS = { address1: :line1, address2: :line2, zip: :zipcode }
	DEFAULT_ORDER_BY = :name
	DEFAULT_ORDER_TYPE = :asc
  SEARCH_QUERY_PARAM = 'q'
  SKIP_PRIVILEGE_QUERY_PARAM = 'location_dropdown'
  SEARCH_FIELDS = [SEARCH_QUERY_PARAM, 'qf']
	INDEX_FIELDS = %w(query workspace_id).freeze
  MAX_NAME_LENGTH = 511
	API_LOCATIONS_LIMIT = 1500 # increased limit to unblock a customer FS-96855
	ENHANCED_API_LOCATIONS_LIMIT = 5000 # will be enabled only for this customer FS-175308. Clean-up will be done after supporting lookup for location field in ticket filters.
	ATTRIBUTES_TO_BE_STRIPPED = %w(name contact_name email phone address1 address2 city country state zip).freeze
	ALLOWED_ORDER_BY_FIELDS = %w[name contact_name phone country zip].freeze
end
