module Asset::AssetFilterHelper
	def create_asset_filter(params)
		af=@account.asset_filters.new(Cmdb::Filters::CustomAssetFilter::MODEL_NAME).deserialize_from_params(params)
		af.name= params[:filter_name]
		af.visibility={:visibility => params[:visibility],:user=>User.current}
		af.save!
		af
	end

	def create_filter_of_type(type_id)
		params = {"filter_name"=> Faker::Name.name,
				 "data_hash"=>[],
				 "ci_type_id" => type_id,
				 "wf_model"=>"Cmdb::ConfigItem",
				 "wf_order"=>"created_at",
				 "wf_order_type"=>"desc",
				 "visibility"=> Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]}
		create_asset_filter(HashWithIndifferentAccess.new(params))
	end

	def create_filter_with_all_assets
		params = {"filter_name"=> Faker::Name.name,
				 "data_hash"=>[],
				 "wf_model"=>"Cmdb::ConfigItem",
				 "wf_order"=>"created_at",
				 "wf_order_type"=>"desc",
				 "visibility"=> Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]}
		create_asset_filter(HashWithIndifferentAccess.new(params))
	end

	def filter_params(options_arr)
		hsh = { sEcho:'3', iColumns:'10', sColumns:'', iDisplayStart:'0',
			iDisplayLength:'50', mDataProp_0:'id', mDataProp_1:'name', mDataProp_2:'ci_type_name',
			mDataProp_3:'location_name', mDataProp_4:'used_by', mDataProp_5:'department_name', mDataProp_6:'agent_name', mDataProp_7:'impact', mDataProp_8:'asset_tag', mDataProp_9:'group_name',
			sSearch:'', bRegex:'false', sSearch_0:'', bRegex_0:'false', bSearchable_0:'true', sSearch_1:'',
			bRegex_1:'false', bSearchable_1:'true', sSearch_2:'', bRegex_2:'false', bSearchable_2:'true',
			sSearch_3:'', bRegex_3:'false', bSearchable_3:'true', sSearch_4:'', bRegex_4:'false',
			bSearchable_4:'true', sSearch_5:'', bRegex_5:'false', bSearchable_5:'true', sSearch_6:'',
			bRegex_6:'false', bSearchable_6:'true', sSearch_7:'', bRegex_7:'false', bSearchable_7:'true', sSearch_8:'',
			bRegex_8:'false', bSearchable_8:'true', sSearch_9:'', bRegex_9:'false', bSearchable_9:'true', iSortCol_0:'1',
			sSortDir_0:'asc', iSortingCols:'1', bSortable_0:'false', bSortable_1:'true', bSortable_2:'true', bSortable_3:'true',
			bSortable_4:'true', bSortable_5:'true', bSortable_6:'true', bSortable_7:'true', bSortable_8:'true', bSortable_9:'true',
			filter_name:'all_assets', iSortCol_0_name:'name' }
		hsh[:filter_params] = ActiveSupport::JSON.encode({filter_name:'unsaved_view', wf_order:'created_at', wf_order_type:'asc', page:'1', total_entries:'0', unsaved_view:true, data_hash: ActiveSupport::JSON.encode(options_arr || [])})
		hsh
	end
end
