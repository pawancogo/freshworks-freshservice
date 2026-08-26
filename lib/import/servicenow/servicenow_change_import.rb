class Import::Servicenow::ServicenowChangeImport < BaseWorker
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

	def load_objects params
		domain_url = params[:domain_url]
		user_name = params[:user_name]
		password = params[:password]
		@offset = params[:change_offset]
		@limit = params[:change_limit]
		@snow_object = Import::Servicenow::RestClientWrapper.new({:user_name=>user_name,:password =>password,:domain_url => domain_url})
		@current_account = Account.current
		@module_name = :change 
	end

	def perform_import
		begin
			disable_notification(@current_account.id)
			set_snow_fs_mapping
			start_change_creation		
		rescue RestClient::Unauthorized => e
			FsLogger.import("Stopping Import for account_id::#{@current_account.id} due to change import batch failed for account_id::#{@current_account.id} from #{@offset+1} to #{@offset+@limit} due to #{e.message}")
			handle_unauthorized_error(@current_account.id)
		rescue => e
			#puts e.message
			FsLogger.import("Change import batch failed for account_id::#{@current_account.id} from #{@offset+1} to #{@offset+@limit} due to #{e.message}")
			raise "error"
		ensure
			enable_notification(@current_account.id)
		end
	end

	def start_change_creation
		FsLogger.import("Starting change creation for account_id::#{@current_account.id} from #{@offset+1} to #{@offset+@limit}")
		(@snow_object.change(@offset,@limit)).each do |change_hash|
			#assigning the change params to instance variable, so that it will be used in all the functions
			@module_hash = change_hash
			display_id = find_snow_field_value(:change_id)
			display_id.gsub!(/[^0-9]/i, '') 
			display_id  = display_id.to_i
			if display_id == 0
				FsLogger.import("Change skipped since change doesn't have integer #{find_snow_field_value(:change_id)}")
				next
			end
			change_params = {}
			requester_id = find_snow_field_value(:requester_id)
			responder_id = find_snow_field_value(:responder_id)
			group_id     = find_snow_field_value(:group_id)
			impact = find_snow_field_value(:impact)
			priority = get_other_mapping_fields(@snow_fs_field_value_mapping[:priority], find_snow_field_value(:priority))
			status = get_other_mapping_fields(@snow_fs_field_value_mapping[:status],find_snow_field_value(:status))
			type = get_other_mapping_fields(@snow_fs_field_value_mapping[:type],find_snow_field_value(:type))
			risk = get_other_mapping_fields(@snow_fs_field_value_mapping[:risk],find_snow_field_value(:risk))
			change_params[:requester_id] =   (requester_id.blank? or @users_hash[requester_id].blank?) ? @users_hash["system_user"] : @users_hash[requester_id]
			change_params[:owner_id] = responder_id.blank? ? nil : @users_hash[responder_id]
			change_params[:subject] = find_snow_field_value(:subject)
			change_params[:group_id] = group_id.blank? ? nil : @group_hash[group_id]
			change_params[:status] = status if status
			change_params[:priority] = priority.to_i if priority
			change_params[:impact] = impact.to_i if impact
			change_params[:risk] = risk if risk
			change_params[:type] = type if type
			change_params[:created_at] = find_snow_field_value(:created_at)
			change_params[:planned_start_date] = find_snow_field_value(:planned_start_date)
			change_params[:planned_end_date] = find_snow_field_value(:planned_end_date)
			change_params[:import_id] = display_id
			description_html = ("<html>" + find_snow_field_value(:description).to_s + "</html>").gsub(/(?:\n\r?|\r\n?)/, '<br>')
			change_params.merge!(:change_body_attributes => {:description_html => description_html})					
			change_params.merge!({:change_state_attr => {:closed_at => find_snow_field_value(:closed_at), :assigned_at => find_snow_field_value(:assigned_at)}})
			change_params.merge!({:change_impact_attributes => {:description_html => ("<html>" + find_snow_field_value(:change_impact).to_s + "</html>").gsub(/(?:\n\r?|\r\n?)/, '<br>')}})
			change_params.merge!({:change_reason_attributes => {:description_html => ("<html>" + find_snow_field_value(:change_reason).to_s + "</html>").gsub(/(?:\n\r?|\r\n?)/, '<br>')}})
			change_params.merge!({:change_plan_attributes =>   {:description_html => ("<html>" + find_snow_field_value(:change_plan).to_s + "</html>").gsub(/(?:\n\r?|\r\n?)/, '<br>')}})
			change_params.merge!({:backout_plan_attributes =>  {:description_html => ("<html>" + find_snow_field_value(:backout_plan).to_s + "</html>").gsub(/(?:\n\r?|\r\n?)/, '<br>')}})
			change_params.merge!({ :category => find_picklist(:category),:sub_category => find_picklist(:sub_category),:item_category => find_picklist(:item_category)}) if @current_account.features_included?(:default_category)
			#build custom hash
			custom_hash = create_custom_fields_hash
			@module_obj = Import::Services::Change.new({:change_params => change_params,:custom_fields_params => custom_hash}).create_change
			if @module_obj.present?
				 BaseRedis::SpamWatcher.incr_value_of_hash_key(Import::Constants.import_status_hash,'completed_changes')
				 start_note_creation  if check_notes_present? @module_hash["sys_id"]
				 SidekiqWorker.enqueue(Import::Servicenow::ServicenowAttachmentImport , {:model_obj_type => "change", :model_obj_id => @module_obj.display_id,:domain_url => @snow_object.domain_url,  :sys_id => @module_hash["sys_id"] , :user_name => @snow_object.user_name, :password => @snow_object.password }) if check_attachment_present? @module_hash["sys_id"]
			end
		end
	end
end