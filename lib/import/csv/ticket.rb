# frozen_string_literal: true
class Import::Csv::Ticket
include Import::Csv::CommonFunctions

	def perform
		RequestStore.store[:bulk_tag_update] = true
		ticket_id = find_value(:ticket_id)
     	if ticket_id.blank?
			FsLogger.import("Ticket Skipped due to absence of ticket ID in #{@csv_row}")
     		return
      end

	  	unless value_present?(:requester_email)
	  		FsLogger.import("Ticket Skipped due to requester email missing for the ticket: #{ticket_id}")
	  		return
	  	end

	  	unless value_present?(:description)
	  		FsLogger.import("Ticket Skipped due to description not present for the ticket: #{ticket_id}")
	  	   return
	  	end

	  	@invalid_date = nil
		if (datetime_error = validate_date_attributes).present?
     		FsLogger.import("Ticket Skipped due to invalid date time attributes: #{datetime_error} - `#{@invalid_date}` for #{ticket_id}")
     		return
		end

	  	existing_ticket = find_item(ticket_id)
	  	if existing_ticket.present?
	  		unless delta_migration_enabled?(@current_account.id)
	  			FsLogger.import("Ticket skipped as it already exists with import_id: #{ticket_id}")
	    		return
	  		end
	    	FsLogger.import("Ticket already exists with import_id: #{ticket_id} & will be updated as part of this CSV Import")
	   end

		responder = find_responder(:responder_email)
		requester = find_person(:requester_email)
		status 	= find_status
		group = find_group
		department = find_department
		ticket_type = find_ticket_type
	    @date_columns[:updated_at] ||= Time.now.utc.to_datetime
	    #creating ticket_props
		available_assets = find_asset
		props = {
			subject: find_value(:subject),
			ticket_body_attributes: {description_html: format_content(find_value(:description))},
			account_id: @current_account.id,
			status: status,
			ticket_type: ticket_type,
			created_at: @date_columns[:created_at],
			updated_at: @date_columns[:updated_at],
			import_id: ticket_id,
			priority: find_priority,
			email: find_value(:requester_email)
		}
	    props.merge!({ :category => find_picklist(:category),:sub_category => find_picklist(:sub_category),:item_category => find_picklist(:item_category)}) if @current_account.features_included?(:default_category)  
	    props.merge!({:cmdb_requests_attributes => {"item_ids"=> available_assets}}) unless available_assets.empty?
	    if @current_account.urgency_impact_present?
		    props.store(:urgency, find_urgency)
		    props.store(:impact, find_impact)
     end
	    props.store(:responder_id,responder.id) if responder
	   	props.store(:requester_id,requester.id) if requester
	    props.store(:group_id,group.id) if group
	    props.store(:department_id, department.id) if department
	    props.store(:workspace_id, @workspace_id) if @workspace_id
	    #setting due by time
	    due_by = find_value(:due_by)
	    #if due_by is not parsable or not present,due by is set by SLA
	    if due_by
		    begin
		    	due_by = Time.parse(due_by).utc.to_datetime
		    	due_by = valid_dueby due_by
		    rescue
		    	due_by = nil
		    end
		    if due_by
		    	props.store(:due_by,due_by)
		    	props.store(:frDueBy,due_by)
		    	props.store(:manual_dueby,true)
		    end
	    end
	    ticket_states = ticket_states_attributes(status, responder, existing_ticket)
	    props.merge!({ticket_states_attributes: ticket_states})
	    if existing_ticket
	    	ticket = existing_ticket
	    	ticket.update(props)
	    	nice_display_id = nil
	    else
	    	ticket = @current_account.tickets.new(props)
	    	nice_display_id = ticket_id.to_i
	    end

		#saving_ticket and custom fields
		ticket = save_ticket(ticket, nice_display_id, existing_ticket)
		return unless ticket
		#saving-attachments
		attachments = find_value(:attachments_url)
        filenames  = find_value(:file_names)
        tag_names  = find_value(:tags)
        parent_ticket_id = find_value(:parent_ticket)
        save_ticket_tag ticket , tag_names if tag_names
        attachment_username, attachment_password = find_value(:attachment_username), find_value(:attachment_password)
        save_attachments(attachments, ticket, 'ticket', filenames, attachment_username, attachment_password) if attachments
		associate_parent_ticket(parent_ticket_id , ticket) if parent_ticket_id
		RequestStore.store[:bulk_tag_update] = false
	end

	private


	def validate_date_attributes
		@date_columns = {
			created_at: set_time_or_nil(find_value(:created_at)),
			updated_at: set_time_or_nil(find_value(:updated_at)),
			pending_since: set_time_or_nil(find_value(:pending_since)),
			resolved_at: set_time_or_nil(find_value(:resolved_at)),
			closed_at: set_time_or_nil(find_value(:closed_at)),
			assigned_at: set_time_or_nil(find_value(:assigned_at)),
			first_assigned_at: set_time_or_nil(find_value(:first_assigned_at))
		}
		return 'Created-time is empty' unless @date_columns[:created_at]
		return 'Date(s) > Current time' if any_date_greater_than_current_time?
      return check_valid_date_time
	end

	def valid_dueby due_by
		date_diff = due_by - @date_columns[:created_at]
		(date_diff.to_i < Import::Constants::ALLOWED_DUE_DATE_RANGE) ? due_by : nil # due-by has to be within 10 years
	end

	def any_date_greater_than_current_time? 
		@date_columns.values.each do |date_time|
		  next unless date_time
		  (@invalid_date = date_time) and return true if date_time > Time.zone.now
		end
		return false
	end

	def other_date_time_greater_than_created_at?
		created_at = @date_columns[:created_at]
		@date_columns.each do |key, date_time|
			next if key.eql?(:created_at) or !date_time
			(@invalid_date = date_time) and return false if date_time < created_at
		end
		return true
	end

	def other_date_time_less_than_updated_at?
		updated_at = @date_columns[:updated_at]
		@date_columns.each do |key, date_time|
			next if key.eql?(:updated_at) or !date_time
			(@invalid_date = date_time) and return false if date_time > updated_at
		end
		return true
	end

	def check_valid_date_time
		return 'Date(s) < Created-time' unless other_date_time_greater_than_created_at?
		return 'Date(s) > Updated-time' unless other_date_time_less_than_updated_at? if @date_columns[:updated_at]
		return "First-Assigned-date (#{@date_columns[:first_assigned_at]}) > Assigned-date (#{@date_columns[:assigned_at]})" if (@date_columns[:first_assigned_at] and @date_columns[:assigned_at]) and (@date_columns[:first_assigned_at] > @date_columns[:assigned_at])
		return nil
	end

	def save_ticket(ticket, nice_display_id, existing_ticket)
		begin
			ticket = handle_display_id(ticket, nice_display_id) unless existing_ticket
			if existing_ticket || ticket.save_ticket!
				begin
					custom_fields = custom_field.blank? ? {} : fetch_custom_fields(ticket)
					ticket.update({custom_field: custom_fields})
				rescue => e
					if e.message.include?('Mysql2::Error: Data too long')
						handle_long_data(custom_fields, ticket)
					else
						FsLogger.import("Ticket Failed due to #{e.message} for ticket #{nice_display_id} when saving custom fields")
						return false
					end
				end
			end # we will update the resolution_time_by_buisness hours when any specific request comes
		   BaseRedis::SpamWatcher.incr_value_of_hash_key(Import::Constants.import_status_hash, 'tickets_completed')
		   ticket
		rescue => error
			FsLogger.import("Ticket Not Created due to #{error.message} for #{find_value(:ticket_id)}")
		   NewRelic::Agent.notice_error(error)
		   false
		end
	end

	def ticket_states_attributes(status, responder, existing_ticket = nil)
		set_assignment_dates if responder
		set_status_specific_dates(status)
		restore_ticket_states(existing_ticket)
		@date_columns
	end

	def set_assignment_dates
		@date_columns[:first_assigned_at] ||= @date_columns[:created_at]
		@date_columns[:assigned_at] ||= @date_columns[:first_assigned_at]
	end

	def set_status_specific_dates(status)
		case status
		when 4
			set_resolved_status_dates
		when 5
			set_closed_status_dates
		when 3
			set_pending_status_dates
		end
	end

	def set_resolved_status_dates
		@date_columns[:resolved_at] ||= @date_columns[:updated_at]
		@date_columns[:status_updated_at] = @date_columns[:resolved_at]
	end

	def set_closed_status_dates
		@date_columns[:closed_at] ||= @date_columns[:updated_at]
		@date_columns[:resolved_at] ||= @date_columns[:closed_at]
		@date_columns[:status_updated_at] = @date_columns[:closed_at]
	end

	def set_pending_status_dates
		@date_columns[:pending_since] ||= @date_columns[:updated_at]
		@date_columns[:status_updated_at] = @date_columns[:pending_since]
		@date_columns[:sla_timer_stopped_at] = @date_columns[:pending_since]
	end

	def restore_ticket_states(existing_ticket) # restoring empty ticket_states in the updated ticket
		return unless existing_ticket
		@date_columns[:id] = existing_ticket.ticket_states&.id
	end

	# def ticket_state_update ticket
	# 	if (ticket.status == 4 || ticket.status == 5)
	# 	    ticket.change_resolution_time_by_bhrs(ticket.ticket_states.created_at, ticket.ticket_states.resolved_at)
	# 	    ticket.ticket_states.save
	# 	end
	# end

	def find_ticket_type
		return "Incident" unless value_present?(:ticket_type)
		if ["service request","sr","service","servicerequest"].include? find_value(:ticket_type).downcase
			return "Service Request"
		else
			return "Incident"
		end		
	end

	def save_ticket_tag ticket,tag_names
	   begin
			tag_ids = []
   		tag_names.split(',').each do |tag_name|
	        tag = @current_account.tags.find_by(name: tag_name) || @current_account.tags.create(name: tag_name)
	        ticket.tags << tag
				tag_ids << tag.id
			end
      rescue ActiveRecord::RecordInvalid => e
		ensure
			BaseRedis::SpamWatcher.sadd(Redis::RedisKeys.key(:import_ticket_tags, @current_account.id), tag_ids)
		end
   end

   def handle_display_id(ticket, nice_display_id)
   	display_id_exist = @current_account.tickets.find_by(display_id: nice_display_id)
   	ticket.display_id = nice_display_id unless display_id_exist
   	ticket
   end

   def fetch_custom_fields(ticket)
   	custom_fields = {}
   	custom_field.each { |key, _value| custom_fields[key] = find_value(key, custom_field, ticket) }
   	custom_fields
   end

   def handle_long_data(custom_fields, ticket)
		char_field_names = @current_account.ticket_fields.custom_text_fields.map(&:name)
		custom_fields.each do |field_name, field_value|
			custom_fields[field_name] = field_value.truncate(255) if char_field_names.include?(field_name.to_s) && field_value.length > 255
		end
		ticket.update({custom_field: custom_fields})
		FsLogger.import("Limit(255 chars) for custom text fields in ticket #{ticket.display_id} has exceeded. So they are trimed to 255 chars")
   end
end
