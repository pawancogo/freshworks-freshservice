class Cmdb::Filters::AssetPersonalisedColumnsView < Wf::PersonalisedColumnsView
	include Asset::Filters::Constants
	include Asset::AssetFilter

	belongs_to :custom_asset_filter, class_name: "Cmdb::Filters::CustomAssetFilter", :foreign_key => :filter_id

	FILTER_TYPE = { default_asset_filter: 1, custom_asset_filter: 2, asset_association_filter: 9 }

	def columns_list(ci_type=nil,to_query=false)
		data = self.data_set["columns"]
		if to_query
			all_columns = add_asset_type_fields_to_query(data.keys, all_assets_column_list(to_query,data.keys), ci_type)
			all_columns.map{|k,v| v.dup}
		else
			all_columns = add_asset_type_fields(all_assets_column_list(to_query,data.keys), ci_type)
			order_fields all_columns, data, to_query 
		end
	end

	def persist_sort(column_name,order)
		data = data_set
		order = 'asc' unless ['asc','desc'].include?(order)
		data['sort'] = {:column_name => column_name, :order => order}
		self.data_set = data
		self.save!
	end
	
	private

		def order_fields(all_columns, personalised_data, to_query)
		  res =[]
		  position_itr = 0
		  sort_data = self.data_set["sort"]
		  if(sort_data)
		  	order_col = sort_data["column_name"]
		  	order_type = sort_data["order"]
		  end
		  for i in 1..personalised_data.length
		  	selected_key = personalised_data.key(i.to_s)
		  	if all_columns[selected_key]
		  		field = all_columns[selected_key].dup
		  		res << field and next if to_query
		  		position_itr += 1
		  		field[:position] = position_itr
		  		field[:selected] = true
		  		field[:sort_type] = order_type if field[:name].eql?(order_col)
		  		res << field
		  		all_columns.delete(selected_key)
		  	end
		  end
		  position_itr = res.length
		  all_columns.each do |field_name,field|
		  	field_copy = field.dup
		  	res << field_copy and next if to_query
		  	position_itr += 1
		  	field_copy[:position] = position_itr
		  	field_copy[:selected] = false
		  	res << field_copy
		  end
		  res
		end
end
