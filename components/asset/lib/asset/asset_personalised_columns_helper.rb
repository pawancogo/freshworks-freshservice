module Asset::AssetPersonalisedColumnsHelper

	def build_view(col_data=nil)
		@view = current_account.asset_personalised_columns_views.new
		@view.filter_id = @wf_filter.id
		@view.filter_type_id = Cmdb::Filters::AssetPersonalisedColumnsView::FILTER_TYPE[@wf_filter.class.name.underscore.split('/').last.to_sym]
		@view.data_set = {:columns =>  col_data.present? ? col_data : Hash[all_assets_column_list.map{|k,f| [k,f[:position].to_s] if f[:selected]}.compact]}
	end

end
