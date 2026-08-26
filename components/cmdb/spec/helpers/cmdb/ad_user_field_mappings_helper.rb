module Cmdb::AdUserFieldMappingsHelper
	
	def get_params(id = nil)
		params = {
			"cmdb_ad_user_field_mapping"=>
				{"name" => @name,"description"=>"description", 
			 	"fields_map"=>{
			 		"first_name"=>"givenName","department"=>@department}}}
		params["id"] = id if id.present? && id >0
		params
	end

	def create_new_user_field_mapping 
		params = get_params
		ad_user_field_mapping = Cmdb::AdUserFieldMapping.new(params["cmdb_ad_user_field_mapping"])
		ad_user_field_mapping.save
		ad_user_field_mapping
	end

	def check_ad_user_field_mapping(name,department_field)
		usr_fld_map = @account.ad_user_field_mappings.find_by(name: name)
		usr_fld_map.should_not be nil
		usr_fld_map.fields_map["department"].should eql department_field
	end

end
