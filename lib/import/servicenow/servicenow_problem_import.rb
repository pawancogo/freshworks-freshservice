class Import::Servicenow::ServicenowProblemImport < BaseWorker
	sidekiq_options queue: :servicenow_import
	include Import::Servicenow::CommonFunctions
	include Import::Constants
	
    def perform(params)
		Current::MigrationQueue.enable_migration_queue!
		FsLogger.set_job_id(jid)
		load_objects params
		perform_import
	end

	private

	def load_objects(params)
		domain_url = params[:domain_url]
		user_name = params[:user_name]
		password = params[:password]
		@offset = params[:problem_offset]
		@limit = params[:problem_limit]
		@snow_object = Import::Servicenow::RestClientWrapper.new({:user_name=>user_name,:password =>password,:domain_url => domain_url})
		@current_account = Account.current 
		@module_name = :problem
	end

    def perform_import
		begin
            disable_notification(@current_account.id)
			set_snow_fs_mapping
			start_problem_creation		
		rescue RestClient::Unauthorized => e
			FsLogger.import("Stopping Import for account_id::#{@current_account.id} due to problem import batch failed for account_id::#{@current_account.id} from #{@offset+1} to #{@offset+@limit} due to #{e.message}")
			handle_unauthorized_error(@current_account.id)
		rescue => e
			FsLogger.import("Problem import batch failed for account_id::#{@current_account.id} from #{@offset+1} to #{@offset+@limit} due to #{e.message}")
			raise "error"
		ensure
			enable_notification(@current_account.id)
		end
	end

    def start_problem_creation
		FsLogger.import("Starting problem creation for account_id::#{@current_account.id} from #{@offset+1} to #{@offset+@limit}")
		(@snow_object.problem(@offset,@limit)).each do |problem_hash|
			#assigning the problem params to instance variable, so that it will be used in all the functions
			@module_hash = problem_hash
			display_id = find_snow_field_value(:problem_id)
			display_id.gsub!(/[^0-9]/i, '') 
			display_id  = display_id.to_i
			if display_id == 0
				FsLogger.import("Problem skipped since problem doesn't have integer #{find_snow_field_value(:problem_id)}")
				next
			end
			problem_params = {}
			requester_id = find_snow_field_value(:requester_id)
			responder_id = find_snow_field_value(:responder_id)
			group_id     = find_snow_field_value(:group_id)
			status = get_other_mapping_fields(@snow_fs_field_value_mapping[:status],find_snow_field_value(:status))
            priority = get_other_mapping_fields(@snow_fs_field_value_mapping[:priority],find_snow_field_value(:priority))
            impact = get_other_mapping_fields(@snow_fs_field_value_mapping[:impact],find_snow_field_value(:impact))
			problem_params[:requester_id] =   (requester_id.blank? or @users_hash[requester_id].blank?) ? @users_hash["system_user"] : @users_hash[requester_id]
			problem_params[:owner_id] = responder_id.blank? ? nil : @users_hash[responder_id]
			problem_params[:subject] = find_snow_field_value(:subject)
			problem_params[:group_id] = group_id.blank? ? nil : @group_hash[group_id]
			problem_params[:status] = status if status
            problem_params[:priority] = priority if priority
            problem_params[:impact] = impact if impact
			problem_params[:created_at] = find_snow_field_value(:created_at)
			problem_params[:due_by] = find_snow_field_value(:due_by)
			problem_params[:due_by] = valid_dueby(problem_params[:due_by],problem_params[:created_at]) if problem_params[:due_by]
            problem_params[:import_id] = display_id
            problem_params[:known_error] = find_snow_field_value(:known_error)
			description_html = ("<html>" + find_snow_field_value(:description).to_s + "</html>").gsub(/(?:\n\r?|\r\n?)/, '<br>')
			problem_params.merge!(problem_body_attributes: {description_html:  description_html})					
            problem_params.merge!({problem_state_attr: {assigned_at: find_snow_field_value(:assigned_at),closed_at: find_snow_field_value(:closed_at)}})
			problem_params.merge!({problem_cause_attributes:    {user_id: problem_params[:requester_id],description_html:  ("<html>" + find_snow_field_value(:problem_cause).to_s + "</html>").gsub(/(?:\n\r?|\r\n?)/, '<br>')}})
            problem_params.merge!({problem_impact_attributes:   {user_id: problem_params[:requester_id],description_html: ("<html>" + find_snow_field_value(:problem_impact).to_s + "</html>").gsub(/(?:\n\r?|\r\n?)/, '<br>')}})
			problem_params.merge!({problem_symptom_attributes:  {user_id: problem_params[:requester_id],description_html:  ("<html>" + find_snow_field_value(:problem_symptom).to_s + "</html>").gsub(/(?:\n\r?|\r\n?)/, '<br>')}})
			problem_params.merge!({ :category => find_picklist(:category),:sub_category => find_picklist(:sub_category),:item_category => find_picklist(:item_category)}) if @current_account.features_included?(:default_category)
			#build custom hash
			custom_hash = create_custom_fields_hash
			@module_obj = Import::Services::Problem.new({:problem_params => problem_params,:custom_fields_params => custom_hash}).create_problem
			if @module_obj.present?
				 BaseRedis::SpamWatcher.incr_value_of_hash_key(Import::Constants.import_status_hash,'completed_problems')
				 start_note_creation  if check_notes_present? @module_hash["sys_id"]
				 SidekiqWorker.enqueue(Import::Servicenow::ServicenowAttachmentImport , {:model_obj_type => "problem", :model_obj_id => @module_obj.display_id,:domain_url => @snow_object.domain_url,  :sys_id => @module_hash["sys_id"] , :user_name => @snow_object.user_name, :password => @snow_object.password }) if check_attachment_present? @module_hash["sys_id"]
			end
		end
	end
end