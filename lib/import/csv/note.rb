class Import::Csv::Note

	include Import::Csv::CommonFunctions
	include ParserUtil

	def perform		
        s3_path = @csv_row
        s3_file_url = CloudAdapter::Storage.url_for(s3_path , S3_CONFIG[:itil_bucket] , expires_in: 1.hour.to_i)
        notes_json_hash = JSON.parse(RemoteFile.new(s3_file_url).read)

            ticket_id = notes_json_hash.keys.first.to_i
	    
			ticket = find_item(ticket_id)
			
			if ticket
				begin
					notes_hash = notes_json_hash[ticket_id.to_s]
					sorted_notes_hash = notes_hash.sort_by { |note| Time.parse(note[model_field[:created_at]]).to_i rescue Time.now.to_i }

					sorted_notes_hash.each do |note_hash|
						@csv_row = note_hash
						note_id = Integer(find_value(:note_id)) rescue 0

						if note_id.zero? # If provided note ID is 0 or exceptionally rescued to be 0
							FsLogger.import("Note Skipped due to invalid ID in #{@csv_row}")
							next
						end

						body = format_content(find_value(:body))
						unless body
							FsLogger.import("Note Skipped due to absence of body for note: #{note_id} in ticket: #{ticket_id}")
							next
						end

						user_email = find_value(:note_created_by)
						unless user_email
							FsLogger.import("Note Skipped due to absence of user email for note: #{note_id} in ticket: #{ticket_id}")
							next
						end

						user = find_person(:note_created_by)
						user = create_new_user(user_email) unless user
						unless user
							FsLogger.import("Note Skipped due to non creation of requester (#{user_email}) for note: #{note_id} in ticket: #{ticket_id}")
							next
						end

						@existing_note = ticket.notes.find_note_with_import_id(note_id).first

						if @existing_note
							unless delta_migration_enabled?(@current_account.id)
								FsLogger.import("Note Skipped as it already exists with import-ID: #{note_id} in ticket: #{ticket_id}")
								next
							end
							FsLogger.import("Note with with import-ID: #{note_id} already exists in ticket: #{ticket_id} & will be updated in this CSV Import")
						end

						is_private = is_note_private
						is_private = false unless user.helpdesk_agent # only agent can add private notes
						created_at = find_value(:created_at)
						created_at = find_date_values(created_at) if created_at
						updated_at = find_value(:updated_at).nil? ? created_at : set_time(find_value(:updated_at))

						note_props = {
							user_id: user.id,
							private: is_private,
							incoming: user.customer?,
							account_id: @current_account.id,
							note_body_attributes: {body_html: body},
							source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note'],
							created_at: created_at,
							updated_at: updated_at
						}
						if @existing_note
							@existing_note.update(note_props)
							@note = @existing_note
						else
							@note = ticket.notes.build(note_props)
							@note.save_note!
						end

						# Updating Import ID for the imported note
						@note.schema_less_note.update({import_id: note_id})

						attachments = find_value(:attachments_url)
						filenames = find_value(:file_names)

						attachment_username, attachment_password = find_value(:attachment_username), find_value(:attachment_password)
						save_attachments(attachments, @note, 'note', filenames, attachment_username, attachment_password) if @note and attachments

						update_ticket_state(ticket, user)
					end
					ticket.ticket_states.save
				rescue => err
					FsLogger.import("Note creation (#{find_value(:note_id)}) failed in ticket: #{ticket_id} due to #{err.message}")
				end
	        else
	        	FsLogger.import("Notes Skipped due to missing ticket with id: #{ticket_id}")
	        end

        CloudAdapter::Storage.delete(s3_path, S3_CONFIG[:itil_bucket])

        BaseRedis::SpamWatcher.incr_value_of_hash_key(Import::Constants.import_status_hash,"completed_notes")
	end

	private


	def is_note_private
   		find_value(:private).to_bool rescue true
	end

	def create_user user_params
		user = UserCreateService.new({user_params: user_params}).call
    	unless user
    	   	return find_person(user_params[:email]) if (user.errors.messages[:base] || []).include? "Email has already been taken"
    	   	return nil
    	end
		user
	end

	def create_new_user user_email
		#parse email
		user_params = {
						:name => parse_email(user_email)[:name],
						:email => user_email
					  }
		return create_user user_params
	end

	def find_date_values(created_at)
	  created_at = set_time(created_at)
      created_at = nil if created_at > Time.now
      created_at
	end

	def update_ticket_state ticket,user

		tkt_state = ticket.ticket_states
		if user.customer?
		  tkt_state.requester_responded_at = @note.created_at
		elsif !@note.private
		  @note.update_note_level_resp_time(tkt_state)
		  tkt_state.agent_responded_at = @note.created_at
		  tkt_state.set_first_response_time(@note.created_at)
		end
	end

end