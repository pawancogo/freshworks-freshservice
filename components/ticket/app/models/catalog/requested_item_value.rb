class Catalog::RequestedItemValue < ApplicationRecord

    include Itil::SaveModelChanges
    
	self.table_name = "catalog_requested_item_values"
	self.primary_key = :id
	
	belongs_to_account
	 # stores_field_data parent_id: 'requested_item_id', parent_class: 'Catalog::RequestedItem',
  #                   parent_name: 'req_item',
  #                   form_id: 'catalog_item_form_id', form_class: 'Catalog::Item',
  #                   form_name: 'catalog_item_form'

	belongs_to :requested_item, :class_name => "Catalog::RequestedItem", :foreign_key => :requested_item_id

	has_one :requested_item_additional_value, class_name: "Catalog::RequestedItemAdditionalValue",
		foreign_key: :requested_item_id, primary_key: :requested_item_id

  	attr_accessor :skip_tz_conv

  delegate *Catalog::RequestedItemAdditionalValue.delegatable_columns, to: :requested_item_additional_value, allow_nil: true 

	# attr_accessor :catalog_item_form_id

	def set_date_value(column,value)
 		self.send(:write_attribute, column.to_sym, value.in_time_zone('UTC'.freeze))
 	end

 	def field_value(column, date_only)
    	return date_only ? self.send(:read_attribute_before_type_cast,column).try(:to_datetime) : self.send(column)
	end

  alias_method :get_date_value, :field_value

  def method_missing(method, *args, &block)
		begin
			super
		rescue NoMethodError, NameError => e
			if account.catalog_extra_fields?
				method = method.to_s
				additional_fields = Catalog::RequestedItemAdditionalValue.column_names
				if method.include?("=") && additional_fields.include?(method.chomp("="))
					additional_value = requested_item.requested_item_value.requested_item_additional_value || requested_item.requested_item_value.build_requested_item_additional_value
					return additional_value.safe_send(method, args.first.nil? ? (method.include?('boolean_ri_') ? 0 : nil) : args.first)
				end
			end
			raise e
		end
	end

end