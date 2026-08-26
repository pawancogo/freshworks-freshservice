# frozen_string_literal: true
module Cmdb::VendorConstants

  FIELDS = %w( name description primary_contact_id contact_name mobile phone email )
  FIELD_MAPPINGS = { address_attributes: :address}
	DEFAULT_ORDER_BY = :name
	DEFAULT_ORDER_TYPE = :asc
	SEARCH_FIELDS= %w( q qf )
	ADDRESS_FIELDS = %w( address1 country state city zip )
	ADDRESS_FIELD_MAPPINGS = { address1: :line1, zip: :zipcode }
  MAX_LENGTH_CONTACT_NAME = 511
  LOAD_OBJECT_EXCEPT = %i(list).freeze
  LIST_FIELDS = %w(product_id q exclude_vendors).freeze
 end
