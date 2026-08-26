class SubscriptionAdmin::Imports::CsvController < SubscriptionAdmin::ImportsController

	include Import::Csv::FileUtil
	include Import::Constants
	skip_around_action :select_shard, only: [:start_import]
	skip_before_action :account_import_running
	skip_before_action :set_import_key, :set_delta_import_key
	skip_before_action :set_ticket_fields_mapping, only: [:import_data], raise: false
	before_action :account_import_running, :set_delta_import_key, only: [:import_data]
	before_action :set_import_key, only: [:import_data, :start_import]
	before_action :fetch_workspaces, only: [:import_data]

	def index
	end

	def import_data
	  begin
		item = @account.build_csv_import({:status => true})
		if item.save
			item.attachments.create(content: params[@source][:file], description: "#{@source} data", account_id: item.account_id, skip_file_type_validation: true)
			check_attachment_for_virus(item.attachments.try(:last))
			save_parameters
			retrieve_fields_mapping
			render 'subscription_admin/imports/csv/mapping'
		end
		rescue CSV::MalformedCSVError => e
			@account.csv_import.try(:destroy)
			flash[:error] = "Unable to parse the uploaded file. Error is - #{e.message}"
			redirect_to admin_imports_url
	  rescue => e
	  	NewRelic::Agent.notice_error(e)
	  	@account.csv_import.try(:destroy)
	  	flash[:error] = e.message.eql?(VIRUS_ERROR) ? VIRUS_ERROR : "Please input the valid details to start the import - '#{e.message}'"
	  	redirect_to admin_imports_url
	  end
	end

	def start_import
		@parameters = params
		handle_import
		respond_to do |format|
     		format.json { render json: {:result => true}}
    	end
	end


private

	def handle_import
		notify_email @parameters["no_of_items"]
		csv_import_params = queue_params
		store_fields_mapping(csv_import_params[:model_field], csv_import_params[:custom_field])
		SidekiqWorker.enqueue(Import::Csv::CsvImport, csv_import_params)
	end

	def check_attachment_for_virus(attachment)
		return unless attachment.present? and (error_msg = attachment.errors.messages).present?
		raise error_msg[:base].try(:[], 0)
	end

	# def set_auto_mapping_hash
	# 	Rails.logger.info 'Mapping of CSV headers with fields started'
	# 	@auto_mapping_hash = {}
	# 	type_hash = PCR.include?(import_type) ? PCR_REGEX : "Import::Constants::#{import_type.upcase}_FIELDS_REGEX".constantize
	# 	@headers.each do |hdr|
	# 		begin
	# 			next if (val = hdr.to_s.downcase.split[0]).blank?
	# 			val = val.split('_')[0] unless val.starts_with?('ticket')
	# 			next if val.blank?
	# 			type_hash.each do |field, regex|
	# 				if val =~ regex or hdr =~ regex
	# 					@auto_mapping_hash[field] = hdr
	# 					break
	# 				end
	# 			end
	# 		rescue => err
	# 			Rails.logger.info "Field mapping failed for #{hdr.inspect} due to #{err.message}"
	# 		end
	# 	end
	# 	Rails.logger.info 'Mapping of CSV headers with fields completed'
	# end

	def queue_params
		parameters = {
						account_id: @parameters['account_id'],
						type_of_import: @parameters['type_of_import'],
						admin_user_id: current_user.id,
						username: @parameters['username'],
						password: @parameters['password'],
						workspace_id: @parameters['workspace_display_id']
					 }
		    parameters[:model_field] = delete_empty_parameters ("model_field")
		    parameters[:custom_field] = delete_empty_parameters ("custom_field") if @parameters["custom_field"]
		    parameters[:attachment_limit] = BaseRedis::SpamWatcher.get_value_from_hash_key(Redis::RedisKeys.key(:zendesk_import_status,@parameters["account_id"]),"attachment_limit")
		    parameters[:attachment_limit] = parameters[:attachment_limit].to_i if parameters[:attachment_limit] 
		parameters	
	end

	def delete_empty_parameters field
		@parameters[field].delete_if {|key, value| value == "" }
	end

	def set_source
		@source = :csv
	end

	def get_csv_headers
		csv = CSV.read(@file_location, headers: true, quote_char: '~')
		csv.headers.to_a.compact.sort
	end

	def get_custom_fields
		Workspace.current.active_ticket_fields.all_custom_fields.map(&:name)
	end

	def fetch_workspaces
		@workspace_display_id = (params['selected_ws'].presence || Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).to_i
		workspace = @account.workspaces.find_by(display_id: @workspace_display_id)
		if workspace
			workspace.make_current
		else
			Rails.logger.info("Workspace not found with display_id - #{@workspace_display_id}")
		end
	end

	def get_itil_custom_fields model
		
		@account.send("#{model}_fields").custom_fields.each_with_object([]) { |field, array| 
		  if field.send(:nested_field?)
		    array << field.name
		    field.nested_fields.pluck(:name).each { |f_name| array << f_name }
		  else
		    array << field.name  
		  end
		}
		
	end

	def get_type_of_import
		params[:csv_type]
	end

	def import_type
		@parameters.present? ? (@parameters["type_of_import"]) : (@type_of_import)
	end

	["ticket", "note", "agent_group", "solution", "change", "problem", "release"].each do |model|
	    define_method "is_#{model}_import?" do
	      import_type == "#{model}"
	    end
    end

	def save_parameters
			@file_location  = save_csv @account
			@headers 	    = get_csv_headers 
			@type_of_import = get_type_of_import
			if is_ticket_import?
				@model_fields  =  TICKET_FIELDS_IN_CSV_IMPORT.dup
				@model_fields.concat([:urgency, :impact]) if @account.urgency_impact_present?
				add_category_fields
				@custom_fields = get_custom_fields
			end
			@model_fields = NOTE_FIELDS_IN_CSV_IMPORT if is_note_import?
			@model_fields = AGENT_GROUP_FIELDS_IN_CSV_IMPORT if is_agent_group_import?
			@model_fields = SOLUTION_FIELDS_IN_CSV_IMPORT if is_solution_import?
			if is_change_import?
				@custom_fields = get_itil_custom_fields :change 
				@model_fields = CHANGE_FIELDS_IN_CSV_IMPORT.dup
				add_category_fields
			end
			if is_problem_import?
				@custom_fields  = get_itil_custom_fields :problem
				@model_fields = PROBLEM_FIELDS_IN_CSV_IMPORT.dup
			    add_category_fields
			end
			if is_release_import?
				@custom_fields = get_itil_custom_fields :release
				@model_fields = RELEASE_FIELDS_IN_CSV_IMPORT.dup
				add_category_fields
			end
			# for easy mapping of fields
			@model_fields = @model_fields.sort
			@custom_fields = @custom_fields&.sort # only for tickets, PCR
			delete_csv_file @file_location
	end

	def retrieve_fields_mapping
		@default_field_mapping, @custom_field_mapping = BaseRedis::SpamWatcher.get_full_hash(default_mapping_key)&.to_hash, BaseRedis::SpamWatcher.get_full_hash(custom_mapping_key)&.to_hash
	end

	def store_fields_mapping(default_mapping, cf_mapping)
		BaseRedis::SpamWatcher.save_full_hash_in_key_with_expiry(default_mapping_key, default_mapping.to_hash, MEMOIZED_FIELD_MAPPING_EXPIRY) if default_mapping.present?
		BaseRedis::SpamWatcher.save_full_hash_in_key_with_expiry(custom_mapping_key, cf_mapping.to_hash, MEMOIZED_FIELD_MAPPING_EXPIRY) if cf_mapping.present?
	end

	def default_mapping_key
		Redis::RedisKeys.multi_key(:prev_csv_fs_mapping, import_type, get_account_id)
	end

	def custom_mapping_key
		Redis::RedisKeys.multi_key(:prev_csv_cf_mapping, import_type, get_account_id)
	end

	def add_category_fields
		@model_fields.concat([:category,:sub_category,:item_category]) if @account.features_included?(:default_category)
	end

end
