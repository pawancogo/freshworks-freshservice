module Software::ApplicationUsersTestHelper

	def create_app_user(args={})
		app = args[:application] || create_application
		user = args[:user] || add_new_user(@account)
		contract_id = args[:contract_id]
		allocated_date = args[:allocated_date] || Date.today - rand(60...100).days
		first_used = args[:first_used] || Date.today - rand(60...100).days
		last_used = args[:last_used] || Date.today
		usage_data = args[:usage_data] || 0
		app_user_params = {application_id: app.id, user_id: user.id, contract_id: contract_id, allocated_date: allocated_date, first_used: first_used, last_used: last_used, usage_data: usage_data}
		app_user_params[:additional_data_attributes] =  args[:additional_data] if args.key?(:additional_data)
		au = Cmdb::ApplicationUser.create!(app_user_params)
		au.reload
	end

	def add_source_to_app_user(args={})
		app_user = args[:app_user] || create_app_user
		source = args[:source] || create_source
		app_user.sources.push(source)
	end

	def create_source(source_name = nil)
		source_name = source_name || "#{Faker::Lorem.characters(number: 8)}_#{Time.now.to_i.to_s}"
		Cmdb::ApplicationUserSource.create!(value: source_name)
	end

	def app_users_index_pattern(app, app_users_array, total_count = 0, private_request = false)
		app_users = []
		app_users_array.each do |user|
			app_users << app_users_show_pattern(user, private_request)["application_user"]
		end
		index_response = { 'application_users' => app_users }
		if private_request
			index_response['meta'] = { 'count' => total_count }
			index_response['meta']['source_list'] = Cmdb::ApplicationUserSource.all.pluck(:choice_id, :name).to_h
			index_response['meta']['license_types'] = fetch_license_types(app) if app.lookup_name == 'microsoft 365'
			index_response['meta']['state_list'] = Software::ApplicationUserConstants::USER_STATE
		end
    return index_response unless app.user_usage_columns_fixed?
    index_response['meta']['usage_columns'] = Software::ApplicationUserConstants::DI_USER_USAGE_COLUMNS_BY_APP_NAME[app.lookup_name].dup
	index_response
	end

	def fetch_license_types(app)
		license_types = Set.new
		app.graph_data.each { |hsh| license_types << hsh[:name] }
		license_types.to_a
	end

	def app_users_success_pattern(app_id, id, private_request = false)
		{ 
			"location_url": "api/#{ private_request ? '_' : 'v2'}/applications/#{app_id}/users/#{id}"
		}
	end

  def app_users_show_pattern(app_user, private_request = false)
    app_user_hash = {
      "id" => app_user.id,
      "user_id" => app_user.user_id,
      "license_id" => app_user.license&.display_id,
      "sources" => app_user.source_names,
			"state" => app_user.staleness_state,
		}

    if private_request
      temp = {
        'user_name' => app_user.user&.name,
        'department_id' => app_user.user_department_id,
        'department_name' => app_user.user_department_name,
        "allocated_date" => app_user.allocated_date&.iso8601,
        "first_used" => app_user.first_used&.iso8601,
        "last_used" => app_user.last_used&.iso8601,
        "created_at" => app_user.created_at&.iso8601,
        "updated_at" => app_user.updated_at&.iso8601
      }
      temp['additional_data'] = app_user.application.user_usage_columns_fixed? ? app_user.fixed_usage_columns_data : { 'usage' => app_user.additional_data&.usage, 'last_sync_date' => app_user.additional_data&.last_sync_date } 
      temp["usage_data"] = app_user.usage_percentage if @account.features_included?(:saas_app_management)
      app_user_hash.merge!(temp)
    else
      app_user_hash.merge!({
        "allocated_date" => format_date_for_api(app_user.allocated_date),
        "first_used" => format_date_for_api(app_user.first_used),
        "last_used" => format_date_for_api(app_user.last_used),
        "created_at" => format_date_for_api(app_user.created_at),
        "updated_at" => format_date_for_api(app_user.updated_at),
        "additional_data" => {
          "usage" => app_user.additional_data&.usage,
          "last_sync_date" => app_user.additional_data&.last_sync_date
        }
      })
    end
    { "application_user" => app_user_hash }
  end

	def app_users_delete_pattern(app_user_ids)
		app_user_ids.map do |app_user_id|
			{
				"id" => app_user_id,
				"http_code" => 204
			}
		end
	end

	def construct_app_user_errors(error_hash)
		error_array = []
		error_hash.each do |error|
			error_array << app_users_error_pattern(error)
		end
		error_array
	end

	def app_users_error_pattern(error)
		{
			"id" => error[:app_user_id],
			"http_code" => error[:http_code],
			"error" => {
				"code" => error[:code],
				"field" => error[:field],
				"nested_field" => nil,
				"http_code" => error[:http_code],
				"message" => error[:message]
			}
		}
	end

	def format_date_for_api(date_val)
		date_val.utc.iso8601 rescue nil
	end

	def user_apps_show_pattern(app_user)
		{
			"id" => app_user.id,
			"app_id" => app_user.application_id,
			"app_name" => app_user.application.name,
			"app_manager_id" => app_user.application.user_id,
			"app_manager_name" => app_user.application.try(:manager).try(:name)
		}
	end

	def user_apps_index_pattern(user_apps_array)
		user_apps = []
		user_apps_array.each do |user|
			user_apps << user_apps_show_pattern(user)
		end
		{
			"application_users" => user_apps,
		}
	end

	def get_rand_usage_data(count = nil)
		no_of_login_days = count || rand(6...55)
		usage_history = []
		no_of_login_days.times do |index|
			usage_history << Time.now.days_ago(index + 5).utc.iso8601
		end
		usage_history.reverse
	end

  # helpers to create users with different usage data
  def create_active_user(user_params = {})
    # Bitcount((1 << 10)-1) / 10days * 100 = 100%
    user_params[:first_used] = Date.today - 10.days
    user_params[:usage_data] = (1 << 10) - 1
    create_app_user(user_params)
  end

  def create_low_usage_user(user_params = {})
    # (Bitcount((1 << num_of_shifts) - 1) / 10days * 100) < threshold
    num_of_shifts = (user_params[:application].minimum_usage_threshold / 10).floor - 1
    user_params[:first_used] = Date.today - 10.days
    user_params[:usage_data] = (1 << num_of_shifts) - 1
    create_app_user(user_params)
  end

  def create_no_usage_user(user_params = {})
    # Bitcount(0) / 5days * 100 = 0%
    user_params[:first_used] = Date.today - 10.days
    create_app_user(user_params)
  end

  def create_no_usage_data_user(user_params = {})
    # Bitcount = 0, first_used is nil, last_used is nil
    app_user = create_app_user(user_params)
    app_user.first_used = nil
    app_user.last_used = nil
    app_user.save
    app_user
  end

  def create_deactivated_user(user_params = {})
  	deactivate_user = add_new_user(@account, {deleted: 1})
  	user_params[:user] = deactivate_user
  	create_app_user(user_params)
	end

	def construct_saas_app_user_additional_data(app_name, old_style = false)
		additional_columns = Software::ApplicationUserConstants::DI_ADDITIONAL_COLUMNS_BY_APP_NAME[app_name]
		usage = []
		additional_data = {}
		additional_columns.each do |col, col_data|
			data = {
				key: col.split('_').map(&:capitalize).join(' '),
				metric: '',
				value: generate_sample_value(col_data, old_style)
			}
			usage << data
		end
		additional_data[:usage] = usage
		additional_data
	end

	def generate_sample_value(col_data, old_style = false)
		data_type = col_data['data_type']
		case data_type
		when /^df_string_\d+$/
			if col_data['choices']
				[col_data['choices'].sample]
			else
				[Faker::Lorem.word]
			end
		when /^df_number_\d+$/
			old_style ? Array.new(1) { rand(1..1000) } : rand(1..1000)
		when /^df_string_array_\d+$/
			Array.new(2) { Faker::Lorem.word }
		end
	end

	def get_value_by_key(data, key, column_mapping)
		column_name = column_mapping[:column_name]
		data = data.find { |item| item[:key] == key }
		case column_name[0..-3]
		when 'df_string_'
			value = data[:value].first
		when 'df_string_array_'
			value ||= {}
			value[:data] = data[:value]
		when 'df_bigint_', 'df_integer_'
			value = (column_mapping.dig(:metric, :type) == 'storage') ? data[:value].send(column_mapping.dig(:metric, :source_unit)) : data[:value]
		else
			value = data[:value]
		end
		value
	end
end
