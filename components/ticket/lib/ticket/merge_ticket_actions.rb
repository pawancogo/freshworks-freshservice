# encoding: utf-8
module Ticket::MergeTicketActions

	include ::Ticket::TicketField::TicketStatus
	include Helpdesk::ToggleEmailNotification
	include ParserUtil
  include Redis::RedisKeys
  include Redis::OthersRedis

	private

		# used by V1 and V2
		def handle_merge
			# to mimick an import like bulk action scenario but not actually disabling any email notifications
			EmailNotification.invalid_disable!(current_account)
			@header = @target_ticket.header_info || {}
	    @source_tickets.each do |source_ticket|
				# move_source_time_sheets_to_target(source_ticket) Doing it in the worker, duplicate code
				
				close_source_ticket(source_ticket)

				update_header_info(source_ticket)
				add_merge_activity_to_target_ticket(source_ticket)
			end
			@target_ticket.save
	    move_source_notes_to_target
			add_header_to_target if !@header.blank?
			# Moving requesters part removed from the feature for now!
			# move_source_requesters_to_target 
			add_note_to_target_ticket
		ensure
			EmailNotification.enable!(current_account)
		end
		
		def add_merge_activity_to_target_ticket(source_ticket)
			@target_ticket.merge_ticket_properties = {
				is_target_ticket: true,
				ticket: {
					id: source_ticket.display_id,
					name: source_ticket.subject,
					human_display_id: source_ticket.human_display_id
				}
			}
		end

		def move_source_notes_to_target
			SidekiqWorker.enqueue( Ticket::MergeTickets,{ :source_ticket_ids => @source_tickets.map(&:display_id),
                                              :target_ticket_id => @target_ticket.id, 
                                              :source_note_private => params[:source][:is_private],
                                              :source_note => params[:source][:note],
                                              :account_id => current_account.id })
	  end

	  	# Moved this function to bg
		def move_source_description_to_target source_ticket
			desc_pvt_note = params[:target][:is_private]
			source_description_note = @target_ticket.notes.build(
				:note_body_attributes => {:body_html => build_source_description_body_html(source_ticket)},
				:private => desc_pvt_note || false,
				:source => Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note'],
				:account_id => current_account.id,
				:user_id => current_user && current_user.id
			)
			source_description_note.save_note
			@source_description_note_ids.merge!({source_ticket.id => source_description_note.id})
		end
	# Moved this function to bg
    def build_source_description_body_html source_ticket
      %{#{I18n.t('helpdesk.merge.bulk_merge.target_merge_description1', :ticket_id => source_ticket.display_id, 
																						      	:full_domain => source_ticket.portal.host)}<br/><br/>
	    <b>#{I18n.t('Subject')}:</b> #{h(source_ticket.subject)}<br/><br/>
	    <b>#{I18n.t('description')}:</b><br/>#{source_ticket.description_html}}
    end

		def move_source_requesters_to_target # Possible dead code
			cc_email_array = @source_tickets.collect{ |source| [ get_cc_email_from_hash(source), 
																	convert_to_cc_format(source) ] if check_source(source) }.flatten().compact
			return unless cc_email_array.any?
			if @target_ticket.cc_email.blank?
				@target_ticket.cc_email = {:cc_emails => cc_email_array.uniq, :fwd_emails => []}
			else	
				cc_email_array += get_cc_email_from_hash(@target_ticket) 
				@target_ticket.cc_email[:cc_emails] = validate_emails(cc_email_array , @target_ticket)
			end
			@target_ticket.save  
		end  

		def move_source_time_sheets_to_target source_ticket
		  source_ticket.time_sheets.each do |time_sheet|
		    time_sheet.update_attribute(:workable_id, @target_ticket.id)
		  end
		end

		def close_source_ticket source_ticket
		  disable_notification
		  source_ticket.parent_ticket = @target_ticket.id
		  source_ticket.skip_closure_rules = true
		  source_ticket.update({
		  	status: CLOSED,
		  	merge_ticket_properties: {
		  		is_target_ticket: false,
		  		ticket: {
		  			id: @target_ticket.display_id,
		  			name: @target_ticket.subject,
						human_display_id: @target_ticket.human_display_id
		  		}
		  	}
		  })
		  enable_notification
		end

		def update_email_redis_on_merge(source_message_id, source_ticket)
			source_ticket_hash, acc_level_thread = Ticket::EmailTicketHelper.get_ticket_hash_and_level_from_redis(current_account, source_message_id)
			return if source_ticket_hash.blank?
			if acc_level_thread
				update_email_redis_on_merge_with_acc_context(source_message_id)
			else
				update_email_redis_on_merge_with_ws_context(source_message_id, source_ticket, source_ticket_hash)
			end
		end

		def update_email_redis_on_merge_with_acc_context(source_message_id)
			ticket_ids = ["#{@target_ticket.display_id.to_s}"]
			Ticket::EmailTicketHelper.set_ticket_hash_with_message_id(current_account, source_message_id, ticket_ids, latest_msg_id: source_message_id, acc_level_thread: true)
		end

		# Updates Redis to reflect the merging of tickets within the same workspace context.
		# Ensures that the email thread mapping in Redis is consistent after tickets are merged in a workspace.
		#
		# @param source_message_id [String] The message ID associated with the source ticket's email thread.
		# @param source_ticket [Helpdesk::Ticket] The ticket being merged into the target ticket.
		# @param source_ticket_hash [Hash] The mapping of workspace IDs to ticket info strings for the source ticket.
		def update_email_redis_on_merge_with_ws_context(source_message_id, source_ticket, source_ticket_hash)
			target_message_id = @header[:message_ids].first
			target_ticket_id = @target_ticket.display_id.to_s
			target_workspace_id = @target_ticket.workspace_id.to_s
			source_ticket_id = source_ticket.display_id.to_s
			source_ticket_hash.each do |ws_id, ticket_list_str|
				ticket_ids = Ticket::EmailTicketHelper.extract_ids_from_ticket_str(ticket_list_str).reject { |id| id == source_ticket_id }
				# If the target and source message IDs are the same, both tickets are part of the same email thread.
				if target_message_id == source_message_id # same email thread
					ticket_hash = source_ticket_hash
				else
					# If the message IDs differ, the tickets originated from different email threads.
					# Fetch the ticket hash for the target thread to ensure correct mapping after merge.
					ticket_hash = Ticket::EmailTicketHelper.get_ticket_hash_from_redis(current_account, target_message_id) # target ticket is created via a different email thread
				end
				latest_message_id = Ticket::EmailTicketHelper.extract_latest_msg_id_from_hash(ticket_hash, target_workspace_id) || target_message_id
				if ticket_list_str.include?("#{source_ticket_id}")
					ticket_ids.unshift(target_ticket_id) unless ticket_ids.include?(target_ticket_id) # TODO esm_ws_email_collab_v1 cleanup: Used to support v1 mapping, considers only the first ticket ID. Can be cleaned up during flag removal.
				end
				Ticket::EmailTicketHelper.set_ticket_hash_with_message_id(current_account, source_message_id, ticket_ids, workspace_id: ws_id, latest_msg_id: latest_message_id)
			end
		end

		# Updates the header information for the target ticket by merging message IDs from the source ticket.
		# When the esm_ws_email_collab_v1 flag is enabled, merge_message_ids is used to track merged threads;
		# otherwise, message_ids is used. This ensures that all relevant email thread IDs are preserved after merging.

		def update_header_info(source_ticket)
			source_header = source_ticket.header_info
			source_header[:message_ids] ||= []
			source_header[:merge_message_ids] ||= []
			@header[:message_ids] ||= []
			@header[:merge_message_ids] ||= []
			target_all_message_ids = @header[:message_ids] + @header[:merge_message_ids]
			source_all_message_ids = source_header[:message_ids] + source_header[:merge_message_ids]
			(source_all_message_ids || []).each do |source_msg_id|
				@header[:merge_message_ids] << source_msg_id unless target_all_message_ids.include?(source_msg_id)
				update_email_redis_on_merge(source_msg_id, source_ticket)
			end
		end

		def add_header_to_target
			@target_ticket.header_info = @header
			@target_ticket.schema_less_ticket.save
		end

		def add_note_to_target_ticket
		  target_pvt_note = @target_ticket.requester_has_email? ? params[:target][:is_private] : true
			@target_note = @target_ticket.notes.build(
				:note_body_attributes => {:body_html => params[:target][:note]},
				:private => target_pvt_note  || false,
				:source => target_pvt_note ? Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note'] : 
																Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['email'],
				:user_id => current_user && current_user.id,
				:from_email => @target_ticket.friendly_reply_email,
				:to_emails => target_pvt_note ? [] : @target_ticket.requester.email.lines.to_a,
				:cc_emails => target_pvt_note ? [] : @target_ticket.cc_email_hash && @target_ticket.cc_email_hash[:cc_emails]
			)
			@target_note.save_note 
			@target_note
		end

		# Moving requesters part removed from the feature for now!
		# def convert_to_cc_format ticket
		#   %{#{ticket.requester} <#{ticket.requester.email}>}
		# end

  #   def get_cc_email_from_hash ticket
  #     ticket.cc_email ? (ticket.cc_email[:cc_emails] ? ticket.cc_email[:cc_emails] : []) : []
  #   end 

		# def check_source source_ticket
		#   source_ticket.requester_has_email? and ( !source_ticket.requester.eql?(@target_ticket.requester) or 
		#   																									get_cc_email_from_hash(source_ticket).any?)
		# end
end	
