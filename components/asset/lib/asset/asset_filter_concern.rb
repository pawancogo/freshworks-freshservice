module Asset::AssetFilterConcern

	extend ActiveSupport::Concern

	def redis_key
		session_id = session[:session_id]
		Itil::RedisKeys::CMDB_ASSET_FILTERS % { account_id: current_account.id, user_id: current_user.id, session_id: session_id }
	end

	def cache_filter_data
		filter_params = {}
		filter_params = params[:filter_params].clone if params[:filter_params].present?
		filter_params[:ci_type_id] = params[:ci_type_id] if params[:ci_type_id].present?
		if params[:is_custom_column] == "true"
			if params[:selected_columns].present?
				@cached_filter_data[:selected_columns] = params[:selected_columns]
				filter_params = @cached_filter_data
			elsif @cached_filter_data.present?
				filter_params[:selected_columns] = @cached_filter_data[:selected_columns]
			else
				filter_params[:selected_columns] = { :name=>"1" }
			end
		end
		set_others_redis_key(redis_key, filter_params.to_json, 24.hours)
		@cached_filter_data = filter_params
	end

	def get_cached_filter_data
		tries = 3
		count = 0
		return @cached_filter_data if @cached_filter_data.present?
		@cached_filter_data = begin
			filters_str = get_others_redis_key(redis_key)
			filters_str ? JSON.parse(filters_str, :symbolize_names => true) : {}
		rescue Exception => e
			NewRelic::Agent.notice_error(e, {:key => redis_key, 
				:value => filters_str,
				:class => filters_str.class.name,
				:uri => request.url,
				:referer => request.referer,
				:count => count,
				:description => "Redis issue"})
			if count<tries
				count += 1
				retry
			else
				return
			end
		end
	end

	def reset_asset_data
		@cookie_data = {filter_name: "all_assets".freeze, ci_type_id: nil, unsaved_view: false, is_custom_column: false, ci_type_changed: false}
		cookies[:asset_data] = JSON.generate(@cookie_data)
	end
	
end
