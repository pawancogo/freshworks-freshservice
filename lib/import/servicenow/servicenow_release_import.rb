class Import::Servicenow::ServicenowReleaseImport < BaseWorker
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
		@offset = params[:release_offset]
		@limit = params[:release_limit]
		@snow_object = Import::Servicenow::RestClientWrapper.new({:user_name=>user_name,:password =>password,:domain_url => domain_url})
		@current_account = Account.current 
		@module_name = :release
	end

	def perform_import
		begin
			disable_notification(@current_account.id)
			set_snow_fs_mapping
			start_release_creation		
		rescue RestClient::Unauthorized => e
			FsLogger.import("Stopping Import for account_id::#{@current_account.id} due to release import batch failed for account_id::#{@current_account.id} from #{@offset+1} to #{@offset+@limit} due to #{e.message}")
			handle_unauthorized_error(@current_account.id)
		rescue => e
			FsLogger.import("Release import batch failed for account_id::#{@current_account.id} from #{@offset+1} to #{@offset+@limit} due to #{e.message}")
			raise "error"
		ensure
			enable_notification(@current_account.id)
		end
	end

	def start_release_creation
		FsLogger.import("Starting release creation for account_id::#{@current_account.id} from #{@offset+1} to #{@offset+@limit}")
		(@snow_object.release(@offset,@limit)).each do |release_hash|
			#assigning the release params to instance variable, so that it will be used in all the functions
			@module_hash = release_hash
			display_id = find_snow_field_value(:release_id)
			display_id.gsub!(/[^0-9]/i, '') 
			display_id  = display_id.to_i
			if display_id == 0
				FsLogger.import("Release skipped since release doesn't have integer #{find_snow_field_value(:release_id)}")
				next
			end
			release_params = {}
			requester_id = find_snow_field_value(:requester_id)
			responder_id = find_snow_field_value(:responder_id)
			group_id     = find_snow_field_value(:group_id)
			status = get_other_mapping_fields(@snow_fs_field_value_mapping[:status],find_snow_field_value(:status))
			priority = get_other_mapping_fields(@snow_fs_field_value_mapping[:priority],find_snow_field_value(:priority))
			release_params[:requester_id] =   (requester_id.blank? or @users_hash[requester_id].blank?) ? @users_hash["system_user"] : @users_hash[requester_id]
			release_params[:owner_id] = responder_id.blank? ? nil : @users_hash[responder_id]
			release_params[:subject] = find_snow_field_value(:subject)
			release_params[:group_id] = group_id.blank? ? nil : @group_hash[group_id]
			release_params[:status] = status if status
			release_params[:priority] = priority if priority
			release_params[:created_at] = find_snow_field_value(:created_at)
			release_params[:planned_start_date] = find_snow_field_value(:planned_start_date)
			release_params[:planned_end_date] = find_snow_field_value(:planned_end_date)
			release_params[:work_start_date] = find_snow_field_value(:work_start_date)
			release_params[:work_end_date] = find_snow_field_value(:work_end_date)
			release_params[:import_id] = display_id
			description_html = ("<html>" + find_snow_field_value(:description).to_s + "</html>").gsub(/(?:\n\r?|\r\n?)/, '<br>')
			release_params.merge!(:release_body_attributes => {:description_html => description_html})					
			release_params.merge!({:release_state_attr => {:assigned_at => find_snow_field_value(:assigned_at)}})
			release_params.merge!({:build_plan_attributes =>   {:user_id => release_params[:requester_id],:description_html => ("<html>" + find_snow_field_value(:build_plan).to_s + "</html>").gsub(/(?:\n\r?|\r\n?)/, '<br>')}})
			release_params.merge!({:test_plan_attributes =>  {:user_id => release_params[:requester_id],:description_html => ("<html>" + find_snow_field_value(:test_plan).to_s + "</html>").gsub(/(?:\n\r?|\r\n?)/, '<br>')}})
			release_params.merge!({ :category => find_picklist(:category),:sub_category => find_picklist(:sub_category),:item_category => find_picklist(:item_category)}) if @current_account.features_included?(:default_category)
			#build custom hash
			custom_hash = create_custom_fields_hash
			@module_obj = Import::Services::Release.new({:release_params => release_params,:custom_fields_params => custom_hash}).create_release
			if @module_obj.present?
				 BaseRedis::SpamWatcher.incr_value_of_hash_key(Import::Constants.import_status_hash,'completed_releases')
				 start_note_creation  if check_notes_present? @module_hash["sys_id"]
				 SidekiqWorker.enqueue(Import::Servicenow::ServicenowAttachmentImport , {:model_obj_type => "release", :model_obj_id => @module_obj.display_id,:domain_url => @snow_object.domain_url,  :sys_id => @module_hash["sys_id"] , :user_name => @snow_object.user_name, :password => @snow_object.password }) if check_attachment_present? @module_hash["sys_id"]
			end
		end
	end
end