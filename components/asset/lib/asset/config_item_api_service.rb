class Asset::ConfigItemApiService 

  include Asset::ConfigItemValidation
  include Cmdb::CmdbConstants

  	def self.api_validation(params,account,ci_item = nil)
		params[:cmdb_config_item][:level_field_attributes] ||= {} 
		params[:cmdb_config_item][:ci_type_id] ||= ci_item.ci_type_id if ci_item
		throw_error("ci_type_id") and return false if params[:cmdb_config_item][:ci_type_id].blank? 
		ci_type = Cmdb::CiType.find_from_cache({id:params[:cmdb_config_item][:ci_type_id]})
	    condition = ci_item.nil? ? "item.required && item_value.blank?" : "item.required && !item_value.nil? && item_value.blank?"
	    arr = ci_type.path_field_objs.inject([]) do |arr, item|
	        item_value = params[:cmdb_config_item][:level_field_attributes][item.name.downcase.to_sym]
	        arr.push(item.label) if eval(condition) 
	        arr
	    end
	    throw_error(arr) and return false unless arr.blank?
	    true
	end

  def initialize(params, account, curr_user)
    @account = account
    @ci_type = @account.ci_types.find_from_cache({id: params[:cmdb_config_item][:ci_type_id]})
    @import_object = fetch_import_object(@account, @ci_type, params, curr_user)
  end

  def create_config_item
    @item_args = @import_object.load_item_attributes
    item = @account.config_items.build(@item_args)
    item.save!
    item
  end

  def update_config_item(item)
    @item_args = @import_object.load_item_attributes(item)
    item.update!(@item_args)
    item
  end

	private

	def validate_item_attributes(ci, fields)
		@import_object.validate_item_attributes(ci, fields)
	end

	def fetch_field_map(params = {})
		@import_object.fetch_field_map(params)
	end

   	def self.throw_error err
   		raise "#{err.to_a.join(',')} is/are mandatory for a config_item"
   	end
end
