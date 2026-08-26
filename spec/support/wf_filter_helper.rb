module WfFilterHelper

  PARAMS1 = {:data_hash=>"[{\"condition\": \"responder_id\", \"operator\": \"is_in\", \"ff_name\": \"default\", \"value\": \"0,-1\"}, {\"condition\": \"group_id\", \"operator\": \"is_in\", \"ff_name\": \"default\", \"value\": \"0,3\"}, {\"condition\": \"created_at\", \"operator\": \"is_greater_than\", \"ff_name\": \"default\", \"value\": \"60\"}, {\"condition\": \"status\", \"operator\": \"is_in\", \"ff_name\": \"default\", \"value\": \"2\"}]", 
    :wf_model=>"Helpdesk::Ticket", :wf_order=>"created_at", :wf_order_type=>"desc", :custom_ticket_filter=>{"visibility"=>{"visibility"=>"3", "user_id"=>"1", "group_id"=>"1"}}}
  PARAMS2 = {:data_hash=>"[{\"condition\": \"responder_id\", \"operator\": \"is_in\", \"ff_name\": \"default\", \"value\": \"0,-1\"}, {\"condition\": \"group_id\", \"operator\": \"is_in\", \"ff_name\": \"default\", \"value\": \"0,3\"}, {\"condition\": \"created_at\", \"operator\": \"is_greater_than\", \"ff_name\": \"default\", \"value\": \"60\"}, {\"condition\": \"due_by\", \"operator\": \"due_by_op\", \"ff_name\": \"default\", \"value\": \"4\"}, {\"condition\": \"status\", \"operator\": \"is_in\", \"ff_name\": \"default\", \"value\": \"2,5\"}, {\"condition\": \"priority\", \"operator\": \"is_in\", \"ff_name\": \"default\", \"value\": \"4\"}, {\"condition\": \"ticket_type\", \"operator\": \"is_in\", \"ff_name\": \"default\", \"value\": \"Incident\"}, {\"condition\": \"source\", \"operator\": \"is_in\", \"ff_name\": \"default\", \"value\": \"8\"}]", 
    :filter_name=>"Blah", :wf_model=>"Helpdesk::Ticket", :wf_order=>"created_at", :wf_order_type=>"desc", :custom_ticket_filter=>{"visibility"=>{"visibility"=>"3", "user_id"=>"1", "group_id"=>"1"}}}

  TAGS_FILTER = { data_hash: "[{\"condition\": \"created_at\", \"operator\": \"is_greater_than\", \"ff_name\": \"default\", \"value\": \"six_months\"}, {\"condition\": \"helpdesk_tags.name\", \"operator\": \"is_in\", \"ff_name\": \"default\", \"value\": \"testfiltertag1\"}]",
    wf_model: 'Helpdesk::Ticket', wf_order: 'created_at', wf_order_type: 'desc', custom_ticket_filter: { 'visibility' => { 'visibility' => '2' }}}

  ASSETPARAMS1 = {:data_hash=>"[{\"condition\": \"impact\", \"operator\": \"is_in\", \"ff_name\": \"default\", \"value\": \"3\"},{\"condition\": \"cmdb_ci_level_0_fields.integer_ci_01\", \"operator\": \"is_in\", \"ff_name\": \"asset_state_1403\", \"value\": \"1\"},{\"condition\": \"cmdb_ci_level_1_fields.decimal_ci_01\", \"operator\": \"is\", \"ff_name\": \"memory_1409\", \"value\": \"8\"}]", 
    :wf_model=>"Cmdb::ConfigItem", :wf_order=>"created_at", :wf_order_type=>"desc",:custom_asset_filter=>{"visibility"=>{"visibility"=>"3", "user_id"=>"1"}}}

  ASSETPARAMS2 = {:data_hash=>"[{\"condition\": \"impact\", \"operator\": \"is_in\", \"ff_name\": \"default\", \"value\": \"1\"},{\"condition\": \"cmdb_ci_level_0_fields.integer_ci_01\", \"operator\": \"is_in\", \"ff_name\": \"asset_state_1403\", \"value\": \"1\"},{\"condition\": \"cmdb_ci_level_1_fields.decimal_ci_01\", \"operator\": \"is\", \"ff_name\": \"memory_1409\", \"value\": \"6\"},{\"condition\": \"cmdb_ci_level_0_fields.decimal_ci_01\", \"operator\": \"is_greater_than\", \"ff_name\": \"cost_1403\", \"value\": \"1000\"},{\"condition\": \"usage_type\", \"operator\": \"is_in\", \"ff_name\": \"default\", \"value\": \"1\"}]", 
    :filter_name => "blah", :wf_model=>"Cmdb::ConfigItem", :wf_order=>"created_at", :wf_order_type=>"desc",:custom_asset_filter=>{"visibility"=>{"visibility"=>"3", "user_id"=>"1"}}}
  
  COMPARABLE_KEYS = [:wf_order, :wf_model, :wf_order_type]
  DEFAULT_FILTER = 'all_tickets'

  def create_filter args 
    params = {:filter_name => Faker::Name.name}.merge(args.symbolize_keys!)
    wf_filter = Helpdesk::Filters::CustomTicketFilter.deserialize_from_params(params)
    visibility_param = params[:custom_ticket_filter]["visibility"] || params[:custom_ticket_filter][:visibility]
    visibility_param["user_id"] = current_user.id if (current_user && !args.delete(:skip_current_user_visibility))
    wf_filter.visibility = visibility_param
    wf_filter.save
    wf_filter
  end

   def create_wf_asset_filter args
    params = {:filter_name => Faker::Name.name}.merge(args.symbolize_keys!)
    asset_filter = Cmdb::Filters::CustomAssetFilter.deserialize_from_params(params)
    visibility_param = params[:custom_asset_filter]["visibility"]
    visibility_param["user_id"] = current_user.id if (current_user && !args.delete(:skip_current_user_visibility))
    asset_filter.visibility = visibility_param
    asset_filter.save
    asset_filter
  end

  def check_filter_equality filter, params
    filter_hash = filter.serialize_to_params
    params_data_hash = JSON.parse params[:data_hash]
    Helpdesk::Filters::CustomTicketFilter::DEFAULT_FILTERS[DEFAULT_FILTER].each do |filter|
      flag = false
      params_data_hash.each { |pdh|
        flag = true and break if filter["condition"] == pdh["condition"]
      }
      params_data_hash << filter unless flag
    end

    COMPARABLE_KEYS.each do |key|
      filter_hash[key].should be_eql(params[key])
    end
    filter.data[:data_hash].should be_eql(params_data_hash)
  end

end