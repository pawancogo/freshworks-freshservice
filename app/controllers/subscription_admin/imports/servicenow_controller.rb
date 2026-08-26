class SubscriptionAdmin::Imports::ServicenowController < SubscriptionAdmin::ImportsController

	include Import::Servicenow::CommonFunctions

	skip_before_action :account_import_running
	skip_before_action :set_import_key
	skip_before_action :set_source
	before_action :account_import_running, only: [:import_data, :start_import]
	before_action :set_import_key, only: [:start_import]
	
	def index
	end

	def import_data
		begin
			@url = params[:url]
			@user_name = params[:user_name]
			@password = params[:password]
			@no_of_items = params[:no_of_items]
			save_parameters
			render 'subscription_admin/imports/servicenow/mapping'
		rescue => e 
			NewRelic::Agent.notice_error(e)
			puts "Error while importing data ::#{e.message}\n#{e.backtrace.join("\n")}"
			handle_error(@account.id,e.message)
			flash[:notice] = "Service Now Import Failed  due to --> #{e.message}"
			redirect_to  admin_imports_path
		end
	end

	def start_import
		@parameters = params
		@parameters["mapping"]["requester_roles"].strip!    # If roles are empty after strip @parameters["mapping"]["requester_roles"] will be nil.
		save_mapping_in_redis
		SidekiqWorker.enqueue(Import::Servicenow::ServicenowImport,queue_params)
		respond_to do |format|
     		format.json { render json: {:result => true}}
    	end
	end

	private

		def save_mapping_in_redis
			SERVICENOW_IMPORT_MODELS.each do |mod_name|
				fields_hash = {}
				next if @parameters["enabled_imports"][mod_name].nil? || @parameters["enabled_imports"][mod_name.to_s].eql?("0")
				fields_hash[:model_fields] = delete_empty_parameters("#{mod_name}_model_fields").symbolize_keys
				fields_hash[:custom_fields] = delete_empty_parameters("#{mod_name}_custom_fields").symbolize_keys if @parameters["#{mod_name}_custom_fields"]
				fields_hash[:mapping_fields] = {}
				SERVICENOW_MAPPING_FIELD_HASH[mod_name].each do |field_name|
					fields_hash[:mapping_fields][field_name] = @parameters["#{mod_name}_#{field_name}"]
				end
				BaseRedis::SpamWatcher.set_key(Redis::RedisKeys.key("snow_fs_#{mod_name}_field_mapping".to_sym,@parameters["account_id"]), fields_hash.to_json)
			end
		end

		def find_domain
			params[:fs_domain]
		end

		def queue_params
			parameters = {
			:account_id => @parameters["account_id"],
			:admin_user_id => current_user.id,
			:user_name => @parameters["user_name"],
			:password => @parameters["password"],
			:url => @parameters["url"],
			:requester_roles => @parameters["mapping"]["requester_roles"] ? @parameters["mapping"]["requester_roles"] : "",      # If @parameters["mapping"]["requester_roles"] is nil we have consider it as a empty string
			:enabled_imports => @parameters["enabled_imports"]
			}   
			parameters	
		end

		def delete_empty_parameters field
			@parameters[field].delete_if {|key, value| value == "" }
		end

		def check_admin_user_privilege
			check_user_previlege(:imports)
		end

		def get_custom_fields
			@account.ticket_field_def.flexifield_def_entries.map(&:flexifield_alias) | @account.memoized_non_filterable_ticket_fields_by_name.keys
		end

		def add_category_fields
			@account.features_included?(:default_category) ? [:category,:sub_category,:item_category] : [] 
		end

		def save_parameters
			sample_incident_url = "/api/now/v1/table/incident?sysparm_limit=1"
		    snow_object = Import::Servicenow::RestClientWrapper.new({:user_name=> @user_name,:password => @password,:domain_url => @url})
			@fields = {}
			begin
				@fields[:ticket] = {
					headers: (snow_object.ticket_fields)[0].keys,
					model_fields: TICKET_FIELDS_IN_SNOW_IMPORT + add_category_fields,
					required_fields: TICKET_REQUIRED_FIELDS,
					mapping_fields: TICKET_MAPPING_FIELDS_IN_SNOW_IMPORT,    
					custom_fields: get_custom_fields,
					status: Hash[@account.ticket_status_values_from_cache.collect {|t| [t.status_id , t.name ] }],
					source: Hash[@account.ticket_sources.collect {|t| [t.choice_id , t.value ] }],
					priority: TicketConstants::PRIORITY_NAMES_BY_KEY,
					urgency: TicketConstants::URGENCY_NAMES_BY_KEY,
					impact: TicketConstants::IMPACT_NAMES_BY_KEY}
			rescue
				FsLogger.import("SNOW Account doesn't have privilege to Ticket Module")
			end
			begin
				@fields[:problem] = { headers: (snow_object.problem_fields)[0].keys,
									model_fields: PROBLEM_FIELDS_IN_SNOW_IMPORT + add_category_fields,
									required_fields: PROBLEM_REQUIRED_FIELDS,
									mapping_fields: PROBLEM_MAPPING_FIELDS_IN_SNOW_IMPORT,
									custom_fields: @account.problem_fields.custom_fields.map(&:name),
									status: Itil::Status.itil_status_names_as_hash_from_cache(@account, "problem"),
									impact: Itil::ProblemConstants::IMPACT_NAMES_BY_KEY,
									priority: Itil::ProblemConstants::PRIORITY_NAMES_BY_KEY}
			rescue
				FsLogger.import("SNOW Account doesn't have privilege to Problem Module")
			end
			begin
				@fields[:change] = { headers: (snow_object.change_fields)[0].keys,
									model_fields: CHANGE_FIELDS_IN_SNOW_IMPORT + add_category_fields,
									required_fields: CHANGE_REQUIRED_FIELDS,
									mapping_fields: CHANGE_MAPPING_FIELDS_IN_SNOW_IMPORT,
									custom_fields: @account.change_fields.custom_fields.map(&:name),
									status: Itil::Status.itil_status_names_as_hash_from_cache(@account, "change"),
									type: Itil::ChangeConstants::TYPE_NAMES_BY_KEY,
									risk: Itil::ChangeConstants::RISK_NAMES_BY_KEY,
									priority: Itil::ChangeConstants::PRIORITY_NAMES_BY_KEY}
			rescue
				FsLogger.import("SNOW Account doesn't have privilege to Change Module")
			end
			begin
				@fields[:release] = { headers: (snow_object.release_fields)[0].keys,
									model_fields: RELEASE_FIELDS_IN_SNOW_IMPORT + add_category_fields,
									required_fields: RELEASE_REQUIRED_FIELDS,
									mapping_fields: RELEASE_MAPPING_FIELDS_IN_SNOW_IMPORT,
									custom_fields: @account.release_fields.custom_fields.map(&:name),
									status: Itil::Status.itil_status_names_as_hash_from_cache(@account, "release"),
									priority: Itil::ReleaseConstants::PRIORITY_TOKEN_BY_KEY}
			rescue
				FsLogger.import("SNOW Account doesn't have privilege to Release Module")
			end
		end

end