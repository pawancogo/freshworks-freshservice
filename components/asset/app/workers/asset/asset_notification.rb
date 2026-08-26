class Asset::AssetNotification < BaseWorker
	
	include Reports::Constants
	include Cmdb::CmdbConstants
	include Cmdb::CmdbHelper 

	sidekiq_options queue: :asset_notification

	NONE_CONSTANT = "None".freeze
	NA_CONSTANT = "NA".freeze
		
	def perform(args)
	  args[:account] = Account.current
	  get_assets_expiry_list(args)
	end

	private

	def get_assets_expiry_list(params) 
		account = params[:account]
		Account.current.workspaces.visible.each do |workspace|
			send_config_item_expiry_notification(params, account, workspace)
		end
	end

	def send_config_item_expiry_notification(params, account, workspace)
		notification_hash = form_notification_hash(workspace || account, params[:notification_type])
		context = workspace || account
		ci_type = account.ci_types.send("#{params[:ci_type_name]}")
		return unless notification_hash.present? && ci_type.present?
		url_info = { protocol: account.url_protocol, full_domain: account.full_domain}
		config_items = get_config_items(context, notification_hash[:notify_before_minutes], ci_type, params[:ci_type_name], params[:ci_type_field_name])
		ci_expiry_list = get_ci_expiry_list_params(params, account, context, config_items, url_info)
		return if ci_expiry_list.blank?
		Sharding.run_on_primary do
			send_email_asset_notification(ci_expiry_list, params[:ci_type_field_name], notification_hash[:email_notification], params[:job_date], params[:ci_type_name], account.id)
			context.config_items.where(id: config_items.collect(&:id)).update_all(expiry_notified: true)
		end
	end

	def get_ci_expiry_list_params(params, account, context, config_items, url_info)
		ci_expiry_list = []
		config_items.each do |config_item|
			ci_expiry_list << {
					name: config_item.name, display_id: config_item.display_id, expiry_date: config_item.expiry_date,
					ci_type: config_item.ci_type.label,
					used_by: config_item.user.nil? ? NONE_CONSTANT : config_item.user.name,
					department: config_item.department.nil? ? NA_CONSTANT : config_item.department.name ,
					managed_by: config_item.agent.nil? ? NONE_CONSTANT : config_item.agent.name,
					product: account.itil_products.find_by(id: config_item.product_id).try(:name),
					vendor: get_vendor_name(account, config_item), serial_no: get_serial_number(params, config_item),
					asset_state:  get_asset_state(params, config_item, account), version: get_version(params, config_item),
					installed_machine: get_installed_machine(params, config_item, context), license_type: get_license_type(params, config_item),
					link: "#{url_info[:protocol]}://#{url_info[:full_domain]}/cmdb/items/#{config_item.display_id}" }
		end
		ci_expiry_list
	end

	def get_vendor_name(account, config_item)
		vendor_name = account.itil_vendors.find_by(id: config_item.vendor_id).try(:name) if config_item.vendor_id
		vendor_name || NONE_CONSTANT
	end

	def get_serial_number(params, config_item)
		serial_number = config_item.s_no if is_hardware_ci?(params[:ci_type_name])
		serial_number || NA_CONSTANT
	end

	def get_asset_state(params, config_item, account)
		asset_state = account.ci_asset_states.find_by(state_id: config_item.ci_asset_state).try(:name) if is_hardware_ci?(params[:ci_type_name])
		asset_state || NA_CONSTANT
	end

	def get_version(params, config_item)
		version = config_item.ci_version unless is_hardware_ci?(params[:ci_type_name])
		version || NA_CONSTANT
	end

	def get_installed_machine(params, config_item, context)
		installed_machine = context.config_items.find_by(id: config_item.ci_installed_machine).try(:name) unless is_hardware_ci?(params[:ci_type_name]) || config_item.ci_installed_machine.nil?
		installed_machine || NA_CONSTANT
	end

	def get_license_type(params, config_item)
		license_type = config_item.ci_license_type unless is_hardware_ci?(params[:ci_type_name])
		license_type || NA_CONSTANT
	end

	def form_notification_hash(account, notification_type)
	  # Workspace is passed in account param for esm enabled accounts
	  email_notification = account.email_notifications.find_by(notification_type: notification_type)
	  return nil unless email_notification.try(:agent_notification)
	  notification_settings = email_notification.notification_settings
	  {:email_notification => email_notification,:notify_before_minutes => notification_settings.notify_before}	
	end

	def get_config_items(context, notify_before_minutes, ci_type, ci_type_name, expiry_field_name)
	  field_details = get_field_details(ci_type, expiry_field_name)
	  get_ci_details_by_type(context, field_details, ci_type, ci_type_name, notify_before_minutes)
	end

	def is_hardware_ci?(name)
	  return name == "hardware"
	end

	def get_ci_details_by_type(context, field_details, ci_type, ci_type_name, notify_before_minutes)
	  table_name = field_details[:expiry_date_details].table_name
	  expiry_column_name = field_details[:expiry_date_details].column_name
	  product_column_name = field_details[:product_details].column_name
	  vendor_column_name = field_details[:vendor_details].column_name
	  if(is_hardware_ci?(ci_type_name))
		serial_number_column_name = field_details[:serial_number_details].column_name
		asset_state_column_name = field_details[:asset_state_details].column_name
		selcted_columns = [ "#{table_name}.#{expiry_column_name} as expiry_date, #{table_name}.#{product_column_name} as product_id,
  		  #{table_name}.#{vendor_column_name} as vendor_id, #{table_name}.#{serial_number_column_name} as s_no,
  		  #{table_name}.#{asset_state_column_name} as ci_asset_state,cmdb_config_items.*" ]	
	  else
	  	version_column_name = field_details[:version_details].column_name
	  	license_type_column_name = field_details[:license_type_details].column_name
	  	installed_machine_column_name = field_details[:installed_machine_details].column_name
		selcted_columns = [ "#{table_name}.#{expiry_column_name} as expiry_date, #{table_name}.#{product_column_name} as product_id,
	 	  #{table_name}.#{vendor_column_name} as vendor_id, #{table_name}.#{license_type_column_name} as ci_license_type, #{table_name}.
	 	  #{installed_machine_column_name} as ci_installed_machine, #{table_name}.#{version_column_name} as ci_version,
	 	  cmdb_config_items.*" ]
	  end
	  ref_id = is_hardware_ci?(ci_type_name) ? CI_TYPES[:hardware] : CI_TYPES[:software]
		context.config_items.active.select(selcted_columns).
		joins(%(INNER JOIN #{table_name} on cmdb_config_items.id = #{table_name}.config_item_id and cmdb_config_items.account_id = #{table_name}.account_id)).
		where(["cmdb_config_items.roots_ref_id = ? and expiry_notified = false and #{table_name}.#{expiry_column_name} <= ? and #{table_name}.#{expiry_column_name} > ?",
		  ref_id,(DateTime.parse(Time.zone.now.to_fs(:db)) + notify_before_minutes.minutes), DateTime.parse(Time.zone.now.to_fs(:db))]).
		includes([:user,:agent,:department,:ci_type]).to_a
	end

	def send_email_asset_notification(ci_expiry_list,expiry_label,email_notification,job_date,ci_type_name,account_id)
	  file_name = "#{account_id}_#{ci_type_name}_assets_#{job_date}"
	  csv_file_path = construct_csv({:ci_expiry_list => ci_expiry_list,:file_name => file_name, :ci_type_name => ci_type_name, :expiry_label => expiry_label.humanize})
	  Itil::Notifier.asset_expiry_notification(email_notification, ci_type_name, job_date, csv_file_path)
	end

	def construct_csv(params)
	  headers = params[:ci_expiry_list].first.keys.inject({}) do |result, key|
	    result[key] = key.to_s.sub('_',' ').camelize
	    result
	  end
	  headers[:expiry_date] = params[:expiry_label]	
	  csv_dir = File.join(Rails.root,"tmp","files")
	  csv_file_path = File.join(FileUtils.mkdir_p(csv_dir),%(#{params[:file_name]}.csv))
	  csv_string = CSV.open(csv_file_path, "w") do |csv|
	  	csv_hash = is_hardware_ci?(params[:ci_type_name]) ? headers.except(:version, :license_type, :installed_machine) :
	  	  headers.except(:serial_no, :asset_state)
	  	csv << csv_hash.values
		params[:ci_expiry_list].each do |list|
		  csv << csv_hash.keys.inject([]) do |result,key|
	  	    result << list[key]
	  	    result
	  	  end
		end
	  end
	  csv_file_path
	end
end
