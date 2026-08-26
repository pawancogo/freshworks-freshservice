# frozen_string_literal: true
class Import::Imports::Tickets 
 include Import::CommonFunctions
 include ParserUtil
 include Itil::LookupMultiselectCommonMethods
 FD_FS_TICKET_SOURCES = {1=>1,2=>2,3=>3,7=>4,9=>5}
 FD_FS_TICKET_SOURCES.default = 2
 URL_REGEX = /^http(?:s)?\:\/\//

=begin
 FD_FS_TICKET_SOURCES maps Freshdesk Ticket Sources to Freshservice Ticket Sources
 1 = email, 2 = portal, 3 = forum, 7= chat, 9 = feedback widget
 Rest of the freshdesk ticket sources are mapped to Portal (2) in Freshservice.
=end

 attr_accessor :params, :ticket_prop, :status, :source, :custom_hash, :ticket_type, :alternate_user

  def initialize(params)
    self.ticket_prop = params[:ticket_prop]
    self.status = params[:status]
    self.source = params[:source]
    self.custom_hash = params[:custom_hash]
    self.ticket_type = params[:ticket_type]
    self.params = params
    @current_account = Account.current
    return if @current_account.blank?
    self.alternate_user = @current_account.users.find_by(email: params[:alternate_email])
    @current_context = set_current_context(params[:workspace_name])
    @filtered_tkt_groups = get_filter_element(:filtered_tkt_groups, @current_account.id)
    @filtered_tkt_status = get_filter_element(:filtered_tkt_status, @current_account.id)
    @filtered_tkt_category = get_filter_element(:filtered_tkt_category, @current_account.id) if is_freshservice?
    self.source = "freshdesk" if is_freshservice?
    Rails.logger.info "~~~~~ In Import::Imports::Tickets - #{params} - #{@current_context.name}"
 end


 def perform
 	ticket_exists = save_ticket
 	unless ticket_exists
	 	ticket_notes_attachments_save(ticket_prop , @ticket)
		set_ticket_tag @ticket if ticket_prop.tags.present?
	 	ticket_custom_fields_save @ticket
	 	#we will stop calculating the resolution_time_by_bhrs for imported tickets as of now. we will consider when any request comes
	 end
 end

 private

  def format_content content
	 content.gsub(/(?:\n\r?|\r\n?)/, '<br>')
  end

 def save_ticket
    BaseRedis::SpamWatcher.incr_value_of_hash_key(import_status_hash(params[:source]), 'tickets_completed')

    #status specific import
    if !@filtered_tkt_status.blank? && @filtered_tkt_status.exclude?(ticket_prop.status_name)
      FsLogger.import("Ticket with id #{ticket_prop.display_id} skipped because the status of the ticket is not included in status specific import")
      return true 
    end

    # category specific import
    if @filtered_tkt_category.present?
    	if ticket_prop.category.nil? || @filtered_tkt_category.exclude?(ticket_prop.category)
        FsLogger.import("Ticket with id #{ticket_prop.display_id} skipped because the category of the ticket is not included in category specific import")
        return true
    	end
    end

    #group specific import
    group = @current_account.groups.find_by(import_id: ticket_prop.group_id.to_i()) unless ticket_prop.group_id.blank?
    unless @filtered_tkt_groups.blank?
      if group.nil? || @filtered_tkt_groups.exclude?(group.name)
        FsLogger.import("Ticket with id #{ticket_prop.display_id} skipped because the group of the ticket is not included in group specific import")
        return true
      end
    end

	  requester = @current_account.users.find_by(import_id: ticket_prop.requester_id) || alternate_user
	  unless requester
	  	FsLogger.import("Ticket Skipped due to missing requester with id #{ticket_prop.requester_id} for ticket #{ticket_prop.display_id}")
	  	return true 
	  end
   	  if (is_freshdesk? && (ticket_prop.deleted.to_bool || ticket_prop.spam.to_bool))
   	  	FsLogger.import("Ticket Skipped due to deleted or spam in Fresdesk for ticket #{ticket_prop.display_id}")
   	  	return true 
   	  end
	  #Rails.logger.debug "Read ticket  with id: #{ticket_prop.display_id} and created time: #{ticket_prop.created_at} and exist:#{ticket_exist}"
	  
	  @existing_ticket = @current_account.tickets.find_by(import_id: ticket_prop.display_id.to_i)

    if @existing_ticket.present?
    	if delta_migration_enabled?(@current_account.id)
    		FsLogger.import("Ticket already exists with import_id: #{ticket_prop.display_id} & will be updated as part of this #{params[:source]} Import")
    	else
    		FsLogger.import("Ticket skipped as it already exists with import_id: #{ticket_prop.display_id}")
    		return true
    	end
    end

	  priority_id = ticket_prop.priority_id.to_i() unless ticket_prop.priority_id.blank?
	  priority_id = 1 if priority_id < 1
	  ticket_updated_at =  Time.parse(ticket_prop.updated_at).utc.to_datetime()
	  props = {:subject=> ticket_prop.subject,
	                    :requester_id => requester.id , 
	                    :account_id => @current_account.id , :status => status, :due_by => (ticket_prop.due_by || ticket_prop.updated_at), :manual_dueby => true,
	                    :ticket_type => ticket_type, :created_at =>Time.parse(ticket_prop.created_at).utc.to_datetime(),
	                    :updated_at => ticket_updated_at , :import_id => ticket_prop.display_id , :priority => priority_id}

	  props[:due_by] = valid_dueby(props[:due_by],ticket_prop.created_at) if props[:due_by]
	  
	  if is_zendesk? && ticket_prop.cc_emails.present?
	  	 cc_emails = fetch_valid_emails(ticket_prop.cc_emails)
	  	 props[:cc_email] = { cc_emails: cc_emails, fwd_emails: [], reply_cc: cc_emails.dup, tkt_cc: cc_emails.dup}
	  end
	  ticket_state = {}
	  # since this file is being used by fd,fs,zd, we will reset source as fd itself for fs as well currently.
	  if is_freshdesk?
	  	props.merge!({:source => FD_FS_TICKET_SOURCES[ticket_prop.source.to_i],
	  				  :ticket_body_attributes => {:description_html => convert_inline_images(ticket_prop.description)}})
	  	# Currently Freshservice only exporting department name as part of export.
	  	unless ticket_prop.department_name.blank?
	  		department = @current_account.departments.find_by(name: ticket_prop.department_name)
	  		props.merge!({:department_id => department.id}) if department 
	  	end
      if ticket_prop.status.to_i == 4 || ticket_prop.status.to_i == 5
        if ticket_prop.status.to_i == 5
          ticket_state = { resolved_at: ticket_updated_at, closed_at: ticket_updated_at }
         else
          ticket_state = { resolved_at: ticket_updated_at }
        end
      end
      ticket_state.store(:created_at, Time.parse(ticket_prop.created_at).utc.to_datetime())
      ticket_state.store(:updated_at, ticket_updated_at)
      props.merge!({ category: ticket_prop.category , sub_category: ticket_prop.sub_category , item_category: ticket_prop.item_category }) if ticket_prop.category.present?
    else
      props[:due_by] = props[:created_at] if props[:due_by] && props[:due_by] < props[:created_at]
      props.merge!({ ticket_body_attributes: { description_html: format_content(ticket_prop.description) }, source: 1 })
      assigned_at = ticket_prop.assigned_at.nil? ? nil : Time.parse(ticket_prop.assigned_at).utc.to_datetime
      first_assigned_at = ticket_prop.first_assigned_at.nil? ? nil : Time.parse(ticket_prop.first_assigned_at).utc.to_datetime()
      ticket_state = { assigned_at: assigned_at , created_at: Time.parse(ticket_prop.created_at).utc.to_datetime(),
                              updated_at: ticket_updated_at , first_assigned_at: first_assigned_at }
      ticket_state.store(:resolved_at , Time.parse(ticket_prop.status_upated_at).utc.to_datetime() ) if ticket_prop.status.to_i > 2
      ticket_state.store(:closed_at , Time.parse(ticket_prop.status_upated_at).utc.to_datetime() ) if ticket_prop.status.to_i > 3
      ticket_state.store(:opened_at , Time.parse(ticket_prop.status_upated_at).utc.to_datetime()) if ticket_prop.status.to_i == 1
      ticket_state.store(:pending_since , Time.parse(ticket_prop.status_upated_at).utc.to_datetime() ) if ticket_prop.status.to_i == 2
      props.merge!({ deleted: true }) if ticket_prop.status.to_i == 5
   end

   ticket_state[:id] = @existing_ticket.ticket_states.id if @existing_ticket && @existing_ticket.ticket_states.present? # Setting resolution time updated at for ticket update
   props[:ticket_states_attributes] = ticket_state
    # importing first response due_by value
    props[:frDueBy ] = ticket_prop.frDueBy ? (valid_dueby(ticket_prop.frDueBy, ticket_prop.created_at)) : props[:due_by]

	  responder = (@current_account.users.find_by(import_id: ticket_prop.responder_id) || alternate_user) if ticket_prop.responder_id.present?
	  
	  props.store(:responder_id , responder.id) if responder
	  props.store(:group_id , group.id) if group
	  props[:workspace_id] = @current_context.display_id

	  if @existing_ticket
	  	@ticket = @existing_ticket
	  	@ticket.update(props)
	  	@nice_display_id = @ticket.display_id.to_i
	  else
	  	@ticket = @current_account.tickets.new(props)
	  	@nice_display_id = ticket_prop.display_id.to_i
	  end

	  begin
	  	begin
	  		@current_account.agent_groups.find_or_create_by(user_id: responder.id, group_id: group.id) if is_zendesk? && group && responder
			rescue ActiveRecord::RecordNotUnique => e
		  end
			display_id_exist = @current_account.tickets.find_by(display_id: @nice_display_id) || @current_account.archived_tickets.find_by(display_id: @nice_display_id)
			@ticket.display_id = @nice_display_id unless display_id_exist
			@ticket.save_ticket!
	  rescue => e
		  FsLogger.import("Ticket Failed due to #{e.message} for ticket #{ticket_prop.display_id}")
	  end
	  false
 	end

 def ticket_custom_fields_save ticket
		unless custom_hash.blank?  
			begin
				Rails.logger.info "~~~ custom_hash1: #{custom_hash.inspect} ~~~"
				custom_hash = self.custom_hash.with_indifferent_access
				Rails.logger.info "~~~ custom_hash2: #{custom_hash.inspect} ~~~"
				ParamsHelper.convert_values_to_ids(ticket, custom_hash)
				ParamsHelper.convert_lookup_values_to_ids(ticket, custom_hash) # single and multi lookup value to id conversion
				ticket.ff_def = @current_account.ticket_field_def.id
				ticket.assign_ff_values(custom_hash, ticket)
				ticket.flexifield.save
				lookup_fields = @current_context.memoized_ticket_lookup_fields
				ms_field_present = false
				lf_field_present = false
				custom_hash.each do |field, _value|
					ms_field_present = true if all_multiselect_fields[field].present?
					lf_field_present = true if lookup_fields[field].present?
					break if ms_field_present && lf_field_present
				end
				ticket.multi_select_values.save if ms_field_present.present?
				# saving non filterable custom fields
				ticket.non_filterable_data.save if ticket.non_filterable_data.present?
				ticket.additional_data&.save
			rescue ActiveRecord::StatementInvalid => e
				if e.message.include?("Mysql2::Error: Data too long")
					ff_char_aliases = @current_context.ticket_fields.custom_text_fields.map(&:name)
					custom_hash.each do |ff_field_alias,ff_field_value|
						custom_hash[ff_field_alias] = ff_field_value.truncate(255) if ff_char_aliases.include?(ff_field_alias.to_s) && ff_field_value.length > 255
					end
					ticket.assign_ff_values(custom_hash, ticket)
					ticket.flexifield.save
					ticket.non_filterable_data.save if ticket.non_filterable_data.present?
					FsLogger.import("Limit(255 chars) for custom text fields in ticket #{ticket.import_id} was exceeded.So they are trimed to 255 chars")
				else
					FsLogger.import("Ticket Failed due to #{e.message} for ticket #{ticket.import_id} when saving custom fields")
				end
			end
		end
 end

 def set_ticket_tag ticket 
   begin
			tag_ids = []
       if is_zendesk?
   	    tag_names = ticket_prop.tags.split(" ")
   	   else
   	   	tag_names = []
   	   	ticket_prop.tags.each {|tag| tag_names << tag.name }
   	   end 
   	   tag_names.each do |tag_name|
	        tag = @current_account.tags.find_by(name: tag_name) || @current_account.tags.create(name: tag_name)
	        ticket.tags << tag
					tag_ids << tag.id
	    end
    rescue => e
    	FsLogger.import("Skipping tag addition to ticket due to #{e.message} for  ticket #{ticket.import_id}")
    ensure
			BaseRedis::SpamWatcher.sadd(import_tag_key, tag_ids)
    end
 end


 def ticket_notes_attachments_save ticket_prop , ticket
		#Notes
		ticket_prop.comments.each_with_index do |comment,i|
			if i == 0 && is_zendesk?
			  unless comment.attachments.empty?
			  	comment.attachments.each do |attachment|
			  		save_attachments(attachment.url, ticket.id, :ticket, attachment.filename, @ticket)
			  	end
			  end
			  next
			end	
		  	save_notes(comment, ticket)
		end
		@ticket.ticket_states.save unless ticket_prop.comments.empty?
		#Attachment
		ticket_prop.attachments.each do |attachment|   
		    save_attachments(attachment.url, ticket.id, :ticket, attachment.filename, @ticket)
		end 
 end

 def save_notes(comment, ticket)
 		comment_id = is_zendesk? ? 'ZEN' : comment.id # no ID for comments in Zendesk
 		return if note_skippable?(comment_id, ticket)
		user_id = comment.user_id
		user = fetch_comment_user(user_id)
		if user.blank?
			FsLogger.import("Note Skipped due to user not present with import-id: #{user_id} for note: #{comment_id} in ticket: #{ticket.import_id}")
			return
		end
    if comment.source.to_i == Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['meta']
    	FsLogger.import("Note Skipped as it is a Meta Note for note: #{comment_id} in ticket: #{ticket.import_id}")
    	return
    end
    created_at, updated_at = parse_and_validate_dates(comment)
    @note = ticket.notes.build(build_note_props(comment, user, created_at, updated_at))
    @note.save_note
    tkt_state = ticket.ticket_states
    handle_ticket_states(tkt_state, user, @note) # set ticket_states at note level
    @note.schema_less_note.update({import_id: comment_id}) if is_freshworks? && delta_migration_enabled?(@current_account.id)
    comment.attachments.each { |attachment| save_attachments(attachment.url, @note.id, :note, attachment.filename) }
 end

  def save_attachments(url, item_id, model, filename = nil, entity = nil)
    if entity && filename.present? && entity.attachments.find_by(content_file_name: filename)
      FsLogger.import("Attachment skipped as already exists with filename: #{filename} for #{model} with import-ID: #{entity.import_id}")
      return
    end
    BaseRedis::SpamWatcher.incr_value_of_hash_key(import_status_hash(params[:source]), 'attachments_queued')
    url = URI::DEFAULT_PARSER.escape(url).gsub('%25', "%")
    attachment_import_params = { item_id: item_id, attachment_url: url, filename: filename,
      model: model, account_id: @current_account.id, source: params[:source]
    }
    attachment_import_params[:workspace_name] = @current_context.name
    SidekiqWorker.enqueue(Import::Zen::ZendeskAttachmentImport, attachment_import_params)
  end

	def is_zendesk?
		source == "zendesk"
	end

	def is_freshdesk?
		source == "freshdesk"
	end

	# rubocop:disable  Naming/PredicateName
	def is_freshservice?
		source == "freshservice"
	end

	def is_freshworks?
		is_freshdesk? || is_freshservice?
	end
	# rubocop:enable  Naming/PredicateName

	def is_private value

			return !value if is_zendesk?
			return value if is_freshdesk?

	end

  def convert_inline_images  body
    return "-" if body.blank?
    desc_html = Nokogiri::HTML(CGI.unescapeHTML(body))
    desc_html.search('img').each do |img_tag|
      if URL_REGEX.match img_tag['src']
          image_url = "#{img_tag['src']}"
          begin
            filename = File.basename(URI.parse(image_url).path)
            file = RemoteFile.new(image_url,nil,nil,filename)
            attachment = @current_account.attachments.build(
                                                          :content => file, 
                                                          :description => "public",
                                                          :attachable_type => "Image Upload", 
                                                          :account_id => @current_account.id
                                                          )
            attachment.save!
            img_tag['src'] = attachment.inline_url
          rescue => e
            NewRelic::Agent.notice_error(e, { :account_id => @current_account.id, :ticket_import_id => ticket_prop.display_id, :image_url => image_url} )
          end
        
      end
    end
 	desc_html.to_s
  end

  def note_skippable?(comment_id, ticket)
  	return false unless is_freshworks? # if zen
 		if ticket.notes.find_note_with_import_id(comment_id).first
 			FsLogger.import("Note Skipped as it already exists with import-id: #{comment_id} in ticket: #{ticket.import_id}")
 			return true
 		end
 		return false
  end

  def parse_and_validate_dates(comment)
  	created_at = Time.parse(comment.created_at).utc.to_datetime
    updated_at = Time.parse(comment.updated_at).utc.to_datetime rescue created_at
    return validate_dates(created_at, updated_at)
  end

  def build_note_props(comment, user, created_at, updated_at)
  	note_props = comment.to_hash.tap { |hs| hs.delete(:public) }.merge({
  		user_id: user.id,
  		private: is_private(comment.public.to_bool),
			incoming: user.customer?,
      account_id: @current_account.id,
      source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note'],
      created_at: created_at,
      updated_at: updated_at
    })
    note_props = note_props.to_hash.tap { |hs| hs.delete(:body) }
    note_props = note_props.to_hash.tap { |hs| hs.delete(:id) } # to avoid inserting note with same ID
    if is_freshdesk?
    	note_props.merge!({deleted: comment.deleted.to_bool,
    					   note_body_attributes: {body_html: convert_inline_images(comment.body)}})
    else
    	note_props.merge!({note_body_attributes: {body_html: format_content(comment.body)}})
    end
    note_props
  end

  def handle_ticket_states(tkt_state, user, note)
    if user.customer?
      tkt_state.requester_responded_at = @note.created_at
    elsif !@note.private
      @note.update_note_level_resp_time(tkt_state)
      tkt_state.agent_responded_at = @note.created_at
      tkt_state.set_first_response_time(@note.created_at)
    end
  end

  def fetch_comment_user(user_id)
	return alternate_user if user_id.blank? # user_id will be blank for system and automation notes
    @current_account.users.find_by(import_id: user_id) || alternate_user
  end
 end
