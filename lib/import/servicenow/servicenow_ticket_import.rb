class Import::Servicenow::ServicenowTicketImport < BaseWorker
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
		@offset = params[:ticket_offset]
		@limit = params[:ticket_limit]
		@snow_object = Import::Servicenow::RestClientWrapper.new({:user_name=>user_name,:password =>password,:domain_url => domain_url})
		@current_account = Account.current
		@module_name = :ticket 
	end

	def perform_import
	    begin
			disable_notification(@current_account.id)
			set_snow_fs_mapping
			start_ticket_creation	
		rescue RestClient::Unauthorized => e
			FsLogger.import("Stopping Import for account_id::#{@current_account.id} due to ticket import batch failed for account_id::#{@current_account.id} from #{@offset+1} to #{@offset+@limit} due to #{e.message}")
			handle_unauthorized_error(@current_account.id)
    	rescue => e
    		FsLogger.import("Ticket import batch failed for account_id::#{@current_account.id} from #{@offset+1} to #{@offset+@limit} due to #{e.message}")
    		raise "error"
    	ensure
    		enable_notification(@current_account.id)
    	end
	end

	def start_note_creation 
		incident_sys_id = @module_hash["sys_id"]
		begin
			(@snow_object.notes(incident_sys_id)).each do |notes_hash|			     
				#puts "saving notes #{notes_hash["sys_id"]}"
				caller_id = @user_name_hash[notes_hash["sys_created_by"]]  
				caller_id = @user_name_hash["system_user"] unless caller_id
				note_hash = {}
				note_hash[:user_id] = caller_id
				if notes_hash["element"] == "comments"
					note_hash[:private] = false 
				else
					note_hash[:private] = true
				end
				note_hash[:created_at] = Time.parse(notes_hash["sys_created_on"]).utc.to_datetime
				note_hash[:updated_at] = note_hash[:created_at]
				note_hash[:created_at], note_hash[:updated_at] = validate_dates(note_hash[:created_at], note_hash[:updated_at])
				note_body = ("<html>" + notes_hash["value"].to_s.strip + "</html>").gsub(/(?:\n\r?|\r\n?)/, '<br>')
				note_hash.merge!(:note_body_attributes => {:body_html => note_body})
				@note = Import::Services::Note.new({:note_params => note_hash,:ticket => @module_obj})
				if @note.create_note
					@tkt_state = @module_obj.ticket_states
					save_attachment note,notes_hash["sys_id"] if check_attachment_present? notes_hash["sys_id"]
				end
			end
			#ticket state will be saved after all the notes has been created.since it is a instance variable, it has be nullifed
			# so that next ticket notes will not get affected.
			if @tkt_state
			   @tkt_state.save 
			end
		rescue RestClient::Forbidden,Import::Servicenow::RestClientWrapper::SnowAPIError,Timeout::Error,RestClient::ResourceNotFound => e
			FsLogger.import("Note creation Failed for account_id::#{@current_account.id}, INC- #{@module_obj.display_id} due to #{e.message}")
			return
		ensure
			@tkt_state = nil
		end
	end

	def start_ticket_creation
		FsLogger.import("Starting ticket creation for account_id::#{@current_account.id} from #{@offset+1} to #{@offset+@limit}")
		(@snow_object.incidents(@offset,@limit)).each do |incident_hash|
			#assigning the ticket params to instance variable, so that it will be used in all the functions
			@module_hash = incident_hash
			display_id = find_snow_field_value(:ticket_id)
			display_id.gsub!(/[^0-9]/i, '') 
			display_id  = display_id.to_i
			if display_id == 0
				FsLogger.import("Ticket skipped since ticket doesn't have integer #{find_snow_field_value(:ticket_id)}")
				next
			end
			ticket_params = {}
			requester_id = find_snow_field_value(:requester_id)
			responder_id = find_snow_field_value(:responder_id)
			group_id     = find_snow_field_value(:group_id)
			created_at = find_snow_field_value(:created_at)
			due_by = find_snow_field_value(:due_by)
			due_by = valid_dueby(due_by,created_at) if due_by
			updated_at = find_snow_field_value(:updated_at)
			resolved_at = find_snow_field_value(:resolved_at)
			closed_at = find_snow_field_value(:closed_at)
			pending_since = find_snow_field_value(:pending_since)
			opened_at = find_snow_field_value(:opened_at)
			assigned_at = find_snow_field_value(:assigned_at)
			first_assigned_at = find_snow_field_value(:first_assigned_at)
			status = get_other_mapping_fields(@snow_fs_field_value_mapping[:status],find_snow_field_value(:status))
			source = get_other_mapping_fields(@snow_fs_field_value_mapping[:source],find_snow_field_value(:source))
			impact = get_other_mapping_fields(@snow_fs_field_value_mapping[:impact],find_snow_field_value(:impact))
			urgency = get_other_mapping_fields(@snow_fs_field_value_mapping[:urgency],find_snow_field_value(:urgency))
			priority = get_other_mapping_fields(@snow_fs_field_value_mapping[:priority],find_snow_field_value(:priority))
			ticket_params[:requester_id] =   (requester_id.blank? or @users_hash[requester_id].blank?) ? @users_hash["system_user"] : @users_hash[requester_id]
			ticket_params[:responder_id] = responder_id.blank? ? nil : @users_hash[responder_id]
			ticket_params[:subject] = find_snow_field_value(:subject)
			ticket_params[:group_id] = group_id.blank? ? nil : @group_hash[group_id]
      # rubocop:disable  Lint/HandleExceptions
   			begin
			  if ticket_params[:group_id] && ticket_params[:responder_id]
			    @current_account.agent_groups.find_or_create_by(user_id: ticket_params[:responder_id], group_id: ticket_params[:group_id])
			  end
			rescue ActiveRecord::RecordNotUnique
		  	end
		 # rubocop:enable  Lint/HandleExceptions
			ticket_params[:status] = status if status
			ticket_params[:priority] = priority if priority
			ticket_params[:source] = source if source
			ticket_params[:impact] = impact if impact
			ticket_params[:urgency] = urgency if urgency
			ticket_params[:created_at] = created_at
			ticket_params[:updated_at] = updated_at
			ticket_params[:import_id] = display_id 
			ticket_params[:due_by] = due_by
			description_html = ("<html>" + find_snow_field_value(:description).to_s + "</html>").gsub(/(?:\n\r?|\r\n?)/, '<br>')
			ticket_params.merge!(:ticket_body_attributes => {:description_html => description_html})					
			ticket_params.merge!({:tkt_state_attr => {:resolved_at => resolved_at,:closed_at => closed_at, :pending_since => pending_since,:opened_at => opened_at,:assigned_at => assigned_at,:first_assigned_at => first_assigned_at }})
			ticket_params.merge!({ :category => find_picklist(:category),:sub_category => find_picklist(:sub_category),:item_category => find_picklist(:item_category)}) if @current_account.features_included?(:default_category)
			#build custom hash
			custom_hash = create_custom_fields_hash
			@module_obj = Import::Services::Ticket.new({:ticket_params => ticket_params,:custom_fields_params => custom_hash}).create_ticket
			if @module_obj.present?
				 BaseRedis::SpamWatcher.incr_value_of_hash_key(Import::Constants.import_status_hash,'tickets_completed')
				 start_note_creation  if check_notes_present? @module_hash["sys_id"]
				 SidekiqWorker.enqueue(Import::Servicenow::ServicenowAttachmentImport , {:model_obj_type => "ticket", :model_obj_id => @module_obj.display_id, :domain_url => @snow_object.domain_url, :sys_id => incident_hash["sys_id"] , :user_name => @snow_object.user_name, :password => @snow_object.password }) if check_attachment_present? @module_hash["sys_id"]
			end
		end
	end

end