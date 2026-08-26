module Asset::AssetPersonalisedColumnsViewsHelper

include Asset::AssetFilter

	def create_view(filter, personalised_columns = nil)
		view = Account.first.asset_personalised_columns_views.new
		view.filter_id = filter.id
		view.user_id = @agent.id
		view.filter_type_id = Cmdb::Filters::AssetPersonalisedColumnsView::FILTER_TYPE[filter.class.name.underscore.split('/').last.to_sym]
		view.data_set = {:columns =>  personalised_columns.present? ? personalised_columns : Hash[all_assets_column_list.map{|k,f| [k, f[:position].to_s] if f[:selected]}.compact ]}
		view.save
	end

end
