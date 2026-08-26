# frozen_string_literal: true

module Helpdesk::Email::EmailProcessingMethods
  include EmailHelper
  include Helpdesk::Utils::Attachment
  include AccountConstants
  include Itil::RedisKeys
  include Redis::AlertRedis
  include Itil::ApprovalHelperMethods
  include Itil::ApprovalByEmail
  include Helpdesk::Email::Msp::HandlerMethods

  ITIL_MODULE_KEYS = {
    "PRB" => "problems",
    "CHN" => "itil_changes",
    "REL" => "releases" 
  }

  COLLAB_STR_ARRAY = ['Invited to Team Huddle - [#', 'Mentioned in Team Huddle - [#', 'mentioned in Team Huddle - [#'].freeze
  LARGE_TEXT_TIMEOUT = 60
  EMAIL_APPROVAL_KEYWORDS = {
    approval: %w(approved approve),
    rejection: %w(rejected reject)
  }.deep_freeze

  def create_article(account, user_id)
    article_params = {}    
    article_params[:title] = params[:subject].gsub( encoded_display_id_regex(account), "" )
    article_params[:description] = cleansed_html || params[:text]
    article_params[:user] = user_id
    article_params[:account] = account.id
    article_params[:content_ids] = params["content-ids"].nil? ? {} : get_content_ids

    article_params[:attachment_info] = JSON.parse(params["attachment-info"]) if params["attachment-info"]
    attachments = {}
    
    if attachment_api_enabled?
      unless article_params[:attachment_info].nil?
        params[:attachments].to_i.times do |i|
          attachments["attachment#{i+1}"] = article_params[:attachment_info]["attachment#{i+1}"]
        end
      end
      article_params[:x_attachment_api_enabled] = true
    else
      params[:attachments].to_i.times do |i|
        attachments["attachment#{i+1}"] = params["attachment#{i+1}"]
      end
    end
    
    article_params[:attachments] = attachments

    if !Account.current.esm_ws_email_collab_v1? &&
      duplicate_email_account_context?(
        from_email[:email],
        to_email[:email],
        params[:subject],
        message_id,
        Helpdesk::Email::IncomingEmailHandler::KBASE
      )
      email_processing_log "Duplicate email detected!", to_email[:email] and return
    end

    Helpdesk::KbaseArticles.create_article_from_email(article_params)
    WorkspaceStrategies::Helpers::EmailTicket.fetch(
      :mark_email,
      from: from_email[:email],
      to: to_email[:email],
      subject: params[:subject],
      message_id: message_id,
      type: Helpdesk::Email::IncomingEmailHandler::KBASE,
      email_handler_object: self
    )
  end

  def add_to_or_create_ticket(account, from_email, to_email, user, email_config)
    email_processing_log "To Email is same as system user email. Hence skipping ticket creation" and return if to_email[:email].include?(account.system_user_email) # can we move this to process email perform
    params[:cc] = permissible_ccs(user, params[:cc], account)

    @email_data_hash = {
      account: account,
      from_email: from_email,
      to_email: to_email,
      user: user,
      email_config: email_config,
      display_id_regex: Regexp.new("\\[#{account.ticket_id_delimiter}#{TicketConstants.type_prefixes_for_regex}-([0-9]*)\\]", 'i'),
      can_be_added: true,
      workspace_id: email_config.workspace_id
    }

    return if process_by_approval_content?
    id_only_threading_disabled = !account.id_only_threading?

    process_by_subject or
      (id_only_threading_disabled && process_by_header_content) or
      (id_only_threading_disabled && process_by_email_body) or
      create_ticket(account, from_email, to_email, user, email_config)
  end

  def process_by_subject
    return false if params[:subject].blank? 
    pieces = params[:subject].match(@email_data_hash[:display_id_regex])
    return false unless (pieces && pieces[2])
    display_id = pieces[2]
    Rails.logger.tagged("EMAIL-THREADING") { Rails.logger.info "Found display ID #{display_id} in Email Subject." }
    filter_by_ws = Account.current.esm_ws_email_collab_v1?
    email_added = find_module_type_and_add_email(display_id, pieces[1].upcase, filter_by_ws: filter_by_ws)
    Rails.logger.tagged("EMAIL-THREADING") { Rails.logger.info "Found an existing ticket/module in Email Subject and appended it." } if email_added
    email_added
  end

  def process_by_header_content
    return false unless @email_data_hash[:can_be_added]
    email_workspace_id = @email_data_hash[:workspace_id]
    tickets = tickets_from_headers(@email_data_hash[:from_email], @email_data_hash[:account], email_workspace_id)
    Rails.logger.tagged("EMAIL-THREADING") { Rails.logger.info "Found tickets #{tickets} in Email references(reference, in-reply-to)." } if tickets
    if tickets
      atleast_one_valid_ticket_found = false
      excluded_tickets = []
      tickets.each do |tkt|
        # if tkt found after that only can_be_added_to_ticket? should be checked, else it will assigned @email_data_hash[:can_be_added] as nil, and process_by_email_body could be skipped.
        can_append = can_be_added_to_ticket?(tkt, @email_data_hash[:user], @email_data_hash[:from_email])
        excluded_tickets << tkt.display_id unless can_append
        atleast_one_valid_ticket_found ||= can_append
        Rails.logger.tagged("EMAIL-THREADING") { Rails.logger.info "User is authorized to append a reply to an existing ticket found in email references." } if can_append
        if can_append
          user = @email_data_hash[:user] || get_user(@email_data_hash[:account], @email_data_hash[:from_email] , @email_data_hash[:email_config], true)
          add_email_to_ticket(tkt, @email_data_hash[:from_email], user)
          Rails.logger.tagged("EMAIL-THREADING") { Rails.logger.info "Appended ticket successfully reference found in Email references(reference, in-reply-to)." }
        end
      end
      @email_data_hash[:can_be_added] = atleast_one_valid_ticket_found
      @email_data_hash[:excluded_tickets] = excluded_tickets
      return true if @email_data_hash[:can_be_added]
    end
    false
  end

  def process_by_email_body
    return false unless @email_data_hash[:can_be_added]
    parsed_html = Nokogiri::HTML(params[:html])
    display_span_with_ws = parsed_html.css("span[title='fd_tkt_ws_identifier']").presence || style_with_font_family(parsed_html)
    if display_span_with_ws.blank? || !Account.current.esm_ws_email_collab_v1?
      display_span = parsed_html.css("span[title='fd_tkt_identifier']")
      acc_level_thread = true
    end
    return process_by_email_body_with_acc_context(parsed_html, display_span) if acc_level_thread
    process_by_email_body_with_ws_context(parsed_html, display_span_with_ws)
  end

  # rubocop:disable Metrics/CyclomaticComplexity
  # rubocop:disable Metrics/PerceivedComplexity
  def process_by_email_body_with_acc_context(parsed_html, display_span)
    # Find using hidden identifier span with title fd_tkt_identifier
    if display_span.blank? && !Account.current.skip_ticket_from_id_span?
      # Find using hidden identifier span style with font family fdtktid
      display_span = parsed_html.css("span[style]").select { |x| x.to_s.include?('fdtktid') }
      Rails.logger.info "Matched with hidden identifier span font family: fdtktid, Acc ID: #{Account.current.id}" if display_span.present?
    end
    unless display_span.blank?
      account_identifier = display_span.last.inner_html.split(":")
      display_span.last.remove
      params[:html] = parsed_html.inner_html
      return false if account_identifier[1] && !account_identifier[1].to_i.eql?(Account.current.id)
      human_display_id = account_identifier.first
      return false if human_display_id.nil?
      @cleanHtml = nil
      pieces = human_display_id.match(@email_data_hash[:display_id_regex]) || human_display_id.match("([0-9]+)")
      return false unless pieces
      display_id = pieces[2] || pieces[1]
      Rails.logger.tagged("EMAIL-THREADING") { Rails.logger.info "Found display ID #{display_id} in email body(fd_tkt_identifier)." }
      if find_module_type_and_add_email(display_id, pieces[1].upcase)
        Rails.logger.tagged("EMAIL-THREADING") { Rails.logger.info "Found an existing ticket/module in Email body and appended it." }
        return true
      end
    end
    false
  end
  # rubocop:enable Metrics/CyclomaticComplexity
  # rubocop:enable Metrics/PerceivedComplexity

  # Processes the email body to identify and handle tickets based on workspace context using a two-step process:
  # 1. Finds tickets that match the email_config's workspace ID (filter).
  # 2. Finds tickets that have the email_config's workspace ID mentioned in the email content itself.
  #
  # Example format:
  #   {"workspace_id": "t1,t2,t2:m1"}, {"default": "t1:m1"}
  #
  # - t1, t2: Ticket IDs (e.g., 12345, 67890)
  # - t2:m1: Ticket ID t2 is associated with message ID m1
  #
  # Entries are comma-separated. Some entries may be just ticket IDs, while others may be in the form ticket_id:message_id.
  #
  # @param parsed_html [Nokogiri::HTML::Document] The parsed HTML content of the email body.
  # @param display_span_with_ws [Array<Nokogiri::XML::Element>] Spans containing ticket identifiers and workspace context.
  # @return [Boolean] true if any tickets were found and processed, false otherwise.
  # rubocop:disable Metrics/CyclomaticComplexity
  # rubocop:disable Metrics/PerceivedComplexity
  def process_by_email_body_with_ws_context(parsed_html, display_span_with_ws)
    ticket_ids_in_content = []
    tickets_in_email_config_workspace = []
    display_span_with_ws.reverse_each do |span|
      account_identifier_with_ws = span.inner_html.split(":")
      span.remove
      human_display_id, account_identifier, ticket_workspace_id = account_identifier_with_ws
      next if account_identifier && !account_identifier.to_i.eql?(Account.current.id) || human_display_id.nil?
      pieces = human_display_id.match(@email_data_hash[:display_id_regex]) || human_display_id.match("([0-9]+)")
      next unless pieces
      display_id = pieces[2] || pieces[1]
      if ticket_workspace_id == @email_data_hash[:workspace_id].to_s
        tickets_in_email_config_workspace << display_id
      else
        ticket_ids_in_content << display_id
      end
    end
    ticket_ids_in_content -= tickets_in_email_config_workspace
    all_display_ids = ticket_ids_in_content | tickets_in_email_config_workspace
    all_matched_tickets = @email_data_hash[:account].tickets.visible.where(display_id: all_display_ids)
    ws_matched_tickets = all_matched_tickets.select do |ticket|
      ticket_ids_in_content.include?(ticket.display_id.to_s) &&
        ticket.workspace_id == @email_data_hash[:workspace_id]
    end
    valid_tickets_in_content = all_matched_tickets.select do |ticket|
      tickets_in_email_config_workspace.include?(ticket.display_id.to_s)
    end
    all_tickets = (valid_tickets_in_content + ws_matched_tickets)
    added_note = false
    all_tickets.each do |ticket_obj|
      human_display_id = ticket_obj.human_display_id
      pieces = human_display_id.match(@email_data_hash[:display_id_regex]) || human_display_id.match("([0-9]+)")
      display_id = pieces[2] || pieces[1]
      res = find_module_type_and_add_email(display_id, pieces[1].upcase, ticket: ticket_obj)
      added_note ||= res
    end
    return false if all_tickets.empty?
    params[:html] = parsed_html.inner_html
    Rails.logger.tagged("EMAIL-THREADING") { Rails.logger.info "Found an existing ticket/module in Email body with workspace context and appended it." } if added_note
    added_note
  end
  # rubocop:enable Metrics/CyclomaticComplexity
  # rubocop:enable Metrics/PerceivedComplexity

  def process_by_approval_content?
    newrelic_begin_rescue do
      parsed_html = Nokogiri::HTML(params[:html])
      fd_approval_identifier = parsed_html.css("span[title='fd_aprvl_identifier']")
      return false unless approval_identifier_present?(fd_approval_identifier, parsed_html) || (@approval_keyword, @approval, @approval_identifier_via_jwt_algo = get_approval_identifiers_via_jwt(parsed_html))
      return false if @approval.blank?

      # Avoid approval processing and ticket creation for deleted PIRs
      if @approval.approvable_type == 'Helpdesk::PostIncidentReport' && @approval.approvable.nil?
        Rails.logger.info "Skipping approval processing for deleted PIR: approval_id=#{@approval.id}, account=#{Account.current.id}"
        return true
      end

      return false unless Account.current.email_approval_enabled?(@approval.approvable)

      @approval_keyword ||= approval_content(parsed_html)
      return false unless @approval_keyword =~ /\A(Approved|Approve|Rejected|Reject)\W*\z/i

      Rails.logger.info "account:#{Account.current.id}, approval:#{@approval.id}, from:#{@email_data_hash[:from_email][:email]}, aprvl_content:#{@approval_keyword}"

      return true unless can_be_approved_or_rejected?(@email_data_hash[:from_email][:email])
      set_approval_status_and_remark(@email_data_hash[:user], parsed_html)
    end
  end

  # rubocop:disable Metrics/CyclomaticComplexity
  # rubocop:disable Metrics/PerceivedComplexity
  def find_module_type_and_add_email(display_id, matched_string, ticket: nil, filter_by_ws: false)
    request_types_proc = proc do |ms|
      req_types = %w(CASE QUERY ISSUE REQ)
      req_types.include?(ms)
    end

    return false if display_id.blank?
    case matched_string
    when 'INC', 'SR', request_types_proc, 'MI', 'ALT', /([0-9]+)/ then
      query_conditions = {display_id: display_id}
      query_conditions[:workspace_id] = @email_data_hash[:workspace_id] if filter_by_ws
      ticket = @email_data_hash[:account].tickets.visible.find_by(query_conditions) unless ticket
       if ticket and can_be_added_to_ticket?(ticket, @email_data_hash[:user], @email_data_hash[:from_email]) && (@email_data_hash[:from_email][:email] != ticket.reply_email) # Premature handling for email looping..
        ticket = ticket.parent if ticket.parent and can_be_added_to_ticket?(ticket.parent, @email_data_hash[:user], @email_data_hash[:from_email])
        user = @email_data_hash[:user] || get_user(@email_data_hash[:account], @email_data_hash[:from_email] , @email_data_hash[:email_config], true)
        add_email_to_ticket(ticket, @email_data_hash[:from_email], user)
        return true
      end
    when "PRB","CHN","REL" then
      return false if @email_data_hash[:user].blank?
      mod = @email_data_hash[:account].send(ITIL_MODULE_KEYS[matched_string]).find_by(display_id: display_id)
      if can_be_added_to_module?(mod, @email_data_hash[:user])
        add_email_to_module(@email_data_hash[:account], mod, @email_data_hash[:from_email], @email_data_hash[:user])
        return true
      end
    end

    false
  end
  # rubocop:enable Metrics/CyclomaticComplexity
  # rubocop:enable Metrics/PerceivedComplexity

  def mark_email_on_timeout
    WorkspaceStrategies::Helpers::EmailTicket.fetch(:mark_email, from: from_email[:email], to: to_email[:email], subject: params[:subject], message_id: message_id, email_handler_object: self)
  end

  def send_contact_code_notification(msg, options = {})
    if msg.eql?(:looping_email_issue)
      Helpdesk::TicketNotifier.send_with_sidekiq(:notify_admin_looping_issue, options)
    elsif msg.eql?(:invalid_domain)
      Helpdesk::TicketNotifier.send_with_sidekiq(:notify_admin_for_invalid_domain, options)
      Helpdesk::TicketNotifier.send_with_sidekiq(:notify_sender_for_invalid_domain, options)
    end
  end

  private

  def style_with_font_family(parsed_html)
    return [] unless !Account.current.skip_ticket_from_id_span?
    # Find using hidden identifier span style with font family fdtktwsid
    font_family_with_ws = parsed_html.css("span[style]").select { |x| x.to_s.include?('fdtktwsid') }
    Rails.logger.info "Matched with hidden identifier span font family: fdtktwsid, Acc ID: #{Account.current.id}" if font_family_with_ws.present?
    font_family_with_ws
  end

  def add_email_to_ticket(ticket, from_email, user)
    msg_hash = {}
    # for plain text
    body = params[:body_content_text]
    full_text = params[:text]
    body_html = params[:body_content_html]
    full_text_html = params[:html]
    quoted_text = false

    if params[:quoted_parse_done].nil? or params[:quoted_parse_done].eql?('False')
      text_msg_hash = run_with_timeout(NokogiriTimeoutError) { 
        show_quoted_text(full_text,ticket.reply_email)
      }
      unless text_msg_hash.blank?
        body = text_msg_hash[:body]
        full_text = text_msg_hash[:full_text]
      end

      html_msg_hash = run_with_timeout(NokogiriTimeoutError) { 
        show_quoted_text(cleansed_html, ticket.reply_email,false)
      }
      unless html_msg_hash.blank?
        body_html = html_msg_hash[:body]
        full_text_html = html_msg_hash[:full_text]
      end
    end
    quoted_text = full_text.length > body.length 
    from_fwd_recipients = from_fwd_emails?(ticket, from_email)
    from_fwd_cc_recipients = from_fwd_cc_recipients?(ticket, from_email)
    add_fwd_cc(ticket) if (from_fwd_recipients || from_fwd_cc_recipients) && fwd_cc_enabled?
    from_private_note_recipients = ticket.included_in_private_note_emails?(from_email[:email])
    private_conv = private?(from_fwd_recipients, from_private_note_recipients, from_fwd_cc_recipients, user, ticket, from_email)
    parsed_cc_emails = parse_cc_email
    parsed_cc_emails.delete(ticket.account.kbase_email)
    parsed_cc_emails = {cc_emails: parsed_cc_emails, dropped_cc_emails: params[:dropped_cc_emails]} unless params[:dropped_cc_emails].blank?
    to_emails = parse_to_emails
    #are we doing this ?
    if max_email_limit_reached? "Note", to_emails, parsed_cc_emails
      email_processing_log "You have exceeded the limit of #{TicketConstants.max_email_count} cc emails for the note" and return
    end
    note_params = build_note_params ticket, from_email, user, from_fwd_recipients, body, body_html, full_text, full_text_html, parsed_cc_emails, private_conv, quoted_text
    note = ticket.notes.build note_params
    note_source = set_note_source(user, ticket)
    note.source = note_source if note_source
    
    # it used for ticket import via incoming emails to set created_at will revert this after migration
    if account.import_incoming_email?
      note.created_at = note.updated_at = Time.zone.parse(params[:internal_date])
    end
    newrelic_begin_rescue do
      ticket.cc_email = ticket_cc_emails_hash(ticket, note)
      if (ticket.accessible_in_helpdesk?(user) && !user.deleted?)
        process_email_commands(ticket, user, ticket.email_config, params, note) if user.privilege?(:edit_ticket_properties, ticket)
        email_cmds_regex = get_email_cmd_regex(ticket.account)
        note.note_body.body = body.sub(email_cmds_regex, "") if(!body.blank? && email_cmds_regex)
        note.note_body.body_html = body_html.sub(email_cmds_regex, "") if(!body_html.blank? && email_cmds_regex)
        note.note_body.full_text = full_text.sub(email_cmds_regex, "") if(!full_text.blank? && email_cmds_regex)
        note.note_body.full_text_html = full_text_html.sub(email_cmds_regex, "") if(!full_text_html.blank? && email_cmds_regex)
      end
    end
    
    # Creating attachments without attachable info
    # Hitting S3 outside create-note transaction
    OpenTelemetry.tracer_provider.tracer.in_span("Custom/IncomingEmailHandler/note_attachments") do
      # attachable info will be updated on note save
      note.attachments, note.inline_attachments = process_or_create_attachment(note, ticket.account)
    end

    unless params[:dropped_cc_emails].blank?
      note.cc_emails = {cc_emails: note.cc_emails, dropped_cc_emails: params[:dropped_cc_emails]}
    end
    
    begin
      OpenTelemetry.tracer_provider.tracer.in_span("Custom/IncomingEmailHandler/notes") do
        note.notable = ticket
        if !Account.current.esm_ws_email_collab_v1? &&
          duplicate_email_account_context?(
            from_email[:email],
            parse_to_emails.first,
            params[:subject],
            message_id
          )
          email_processing_log "Duplicate email detected!", to_email[:email] and return
        end
        Rails.logger.info("WS Email Collab: Creating note for ticket: #{ticket.display_id}, from: #{from_email[:email]}, to: #{to_email[:email]}, subject: #{params[:subject]}")
        note.save_note!
        WorkspaceStrategies::Helpers::EmailTicket.fetch(
          :mark_email,
          from: from_email[:email],
          to: to_email[:email],
          subject: params[:subject],
          message_id: message_id,
          email_handler_object: self
        )
      end
    rescue => e
      email_processing_log "Email to note creation failed, message: #{e.message}, errors: #{note.errors.full_messages.to_sentence}", to_email[:email]
      NewRelic::Agent.notice_error(e, { account_id: Account.current.id, errors: note.errors.full_messages.to_sentence })
    ensure
      # Cleaning up attachments on note failure
      cleanup_attachments note if note
    end
  end

  def add_email_to_module(account, mod, from_email, user)
    msg_hash = {}
    body_html = params[:html]

    if params[:quoted_parse_done].nil? or params[:quoted_parse_done].eql?('false')
      msg_hash = run_with_timeout(NokogiriTimeoutError) { 
        show_quoted_text(cleansed_html, account.default_email,false)
      }
      unless msg_hash.blank?
        body_html = msg_hash[:full_text]
      end
    end

    parsed_cc_emails = parse_cc_email
    parsed_cc_emails.delete(account.kbase_email)
    parsed_cc_emails = {cc_emails: parsed_cc_emails, dropped_cc_emails: params[:dropped_cc_emails]} unless params[:dropped_cc_emails].blank?
    note = mod.notes.build(
            :body_html  => body_html,
            :to_emails  => parse_to_emails,
            :cc_emails  => parsed_cc_emails,
            :user_id    => user.id
          )
    begin
      unless params[:dropped_cc_emails].blank?
        note.cc_emails = {cc_emails: note.cc_emails, dropped_cc_emails: params[:dropped_cc_emails]}
      end
      if account.portal_config?(:request_for_change)
        note.private = params["references"]&.include?('private_note')
        note.private = false  if (user.id == mod.requester_id && user.customer?) || parsed_cc_emails.include?(mod.requester.email) || params[:to].include?(mod.requester.email)
      end
      if attachment_api_enabled?
        note.attachments = process_or_create_attachment(note, note.account)
      else
        build_attachments(mod, note)
      end
      note.save!
      WorkspaceStrategies::Helpers::EmailTicket.fetch(
        :mark_email,
        from: from_email[:email],
        to: to_email[:email],
        subject: params[:subject],
        message_id: message_id,
        email_handler_object: self
      )
    rescue => e
      NewRelic::Agent.notice_error(e)
    ensure
      # Cleaning up attachments on note failure
      cleanup_attachments note if note
    end
  end

  def create_ticket(account, from_email, to_email, user, email_config)
    return if user.blank?
    e_email = {}
    workspace = @reset_context || email_config.workspace
    if user.agent? && !user.deleted? && !workspace.disable_agent_forward_enabled?
      e_email = orig_email_from_text
      user = get_user(account, e_email , email_config, true) if e_email.present? && !account.all_email_configs.exists?(reply_email: e_email[:email])
      return if user.blank?
      if WorkspaceStrategies::Helpers::EmailTicket.fetch(:reset_ws?, user, workspace)
        from_email[:original_email] = user.email
        set_context_based_on_msp
      end
    end

    global_cc = parse_all_cc_emails(account.kbase_email, account.support_emails)
    cc_hash = {cc_emails: global_cc, fwd_emails: [], reply_cc: global_cc, tkt_cc: parse_cc_email, tkt_bcc: get_email_array(params[:bcc]) }
    cc_hash[:dropped_cc_emails] = params[:dropped_cc_emails] unless params[:dropped_cc_emails].blank?

    ticket = Helpdesk::Ticket.new(
      :subject => params[:subject],
      :ticket_body_attributes => {:description => params[:text] || "",
                        description_html: cleansed_html(true) || ''},
      :requester => user,
      :to_email => to_email[:email],
      :to_emails => parse_to_emails,
      :cc_email => cc_hash,
      :email_config => email_config,
      :status => ::Ticket::TicketField::TicketStatus::OPEN,
      :source => Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:email]
    )
    # it used for ticket import via incoming emails to set created_at will revert this after migration
    if account.import_incoming_email?
      ticket.created_at = ticket.updated_at = Time.zone.parse(params[:internal_date])
    end
    ticket.workspace_id = @reset_context&.display_id || email_config.workspace_id
    ticket.sender_email = (e_email[:email] || from_email[:email]).to_s.downcase
    ticket = check_for_chat_scources(ticket,from_email)
    check_for_auto_responders(ticket)
    check_support_emails_from(account, ticket, user, from_email)

    newrelic_begin_rescue do
      if (ticket.accessible_in_helpdesk?(user) && !user.deleted?)
        process_email_commands(ticket, user, email_config, params) if user.privilege?(:edit_ticket_properties, ticket)
        email_cmds_regex = get_email_cmd_regex(account)
        ticket.ticket_body.description = ticket.description.sub(email_cmds_regex, "") if(!ticket.description.blank? && email_cmds_regex)
        ticket.ticket_body.description_html = ticket.description_html.sub(email_cmds_regex, "") if(!ticket.description_html.blank? && email_cmds_regex)
      end
    end
    message_key = zendesk_email || message_id
    # Creating attachments without attachable info
    # Hitting S3 outside create-ticket transaction
    OpenTelemetry.tracer_provider.tracer.in_span("Custom/IncomingEmailHandler/ticket_attachments") do
      # attachable info will be updated on ticket save
      ticket.attachments, ticket.inline_attachments = process_or_create_attachment(ticket, account)
    end

    unless params[:dropped_cc_emails].blank?
      ticket.cc_email[:dropped_cc_emails] = params[:dropped_cc_emails]
    end

    begin
      OpenTelemetry.tracer_provider.tracer.in_span("Custom/IncomingEmailHandler/tickets") do
        all_message_ids = []
        if Account.current.esm_ws_email_collab_v1?
          all_message_ids = references.present? ? [references.first] : []
        end
        all_message_ids << message_key if message_key.present?
        ticket.header_info = (ticket.header_info || {}).merge(message_ids: all_message_ids) if all_message_ids.present?
        if !Account.current.esm_ws_email_collab_v1? &&
          duplicate_email_account_context?(
            from_email[:email],
            to_email[:email],
            params[:subject],
            message_id
          )
          email_processing_log "Duplicate email detected!", to_email[:email] and return
        end
        mark_ticket_as_spam(ticket)
        ticket.save_ticket!
        WorkspaceStrategies::Helpers::EmailTicket.fetch(
          :mark_email,
          from: from_email[:email],
          to: to_email[:email],
          subject: params[:subject],
          message_id: message_id,
          email_handler_object: self
        )
        print_spam_data(ticket)
      end
    rescue Aws::S3::Errors::InvalidURI => e
      NewRelic::Agent.notice_error(e, { account_id: Account.current.id})
      raise e
    rescue ActiveRecord::RecordInvalid => e
      email_processing_log "Email to ticket creation failed, message: #{e.message}, errors: #{ticket.errors.full_messages.to_sentence}"
      NewRelic::Agent.notice_error(e, { account_id: Account.current.id, errors: ticket.errors.full_messages.to_sentence})
    rescue => e
      email_processing_log "Exception while processing email to ticket creation, message: #{e.message}"
      NewRelic::Agent.notice_error(e, { account_id: Account.current.id })
    ensure
      # Cleaning up attachments on ticket failure
      cleanup_attachments ticket
    end
    if Account.current.esm_ws_email_collab_v1?
      oldest_message_key = references.first if references.present?
      key_to_set = oldest_message_key || message_key
      ticket_ids = []
      ticket_ids += @email_data_hash[:excluded_tickets] if @email_data_hash[:excluded_tickets].present?
      ticket_ids << ticket.display_id
      set_ticket_id_with_message_id(account, key_to_set, ticket_ids, workspace_id: email_config.workspace_id)
    else
      set_ticket_id_with_message_id(account, message_key, ticket.display_id, workspace_id: email_config.workspace_id)
    end
  end

  def process_or_create_attachment(item, account)
    attachments = []
    inline_attachments = []
    content_id_hash = {}
    inline_count = 0
    notification_added = false
    content_ids = params["content-ids"].nil? ? {} : get_content_ids
    attachment_info = params["attachment-info"].nil? ? {} : JSON.parse(params["attachment-info"]) if attachment_api_enabled?
    
    params[:attachments].to_i.times do |i|
      begin
        if attachment_api_enabled?
          next if attachment_info["attachment#{i+1}"].nil?
          inline = content_ids["attachment#{i+1}"] && verify_inline_attachments(item, content_ids["attachment#{i+1}"])
          att = Helpdesk::Attachment.create_attachment_from_email_params(account, item, attachment_info["attachment#{i+1}"], inline)
        else
          next if params["attachment#{i+1}"].nil?
          inline = content_ids["attachment#{i+1}"] && verify_inline_attachments(item, content_ids["attachment#{i+1}"])
          att = Helpdesk::Attachment.create_for_3rd_party(account, item, params["attachment#{i+1}"], i, inline)
        end
        if att && (att.is_a? Helpdesk::Attachment)
          if inline && !att["content_file_name"].include?(".svg")
            content_id_hash[att.content_file_name+"#{inline_count}"] = content_ids["attachment#{i+1}"]
            inline_count+=1
            inline_attachments.push att
          else
            attachments.push att
          end
        end
      rescue HelpdeskExceptions::AttachmentLimitException => ex
        Rails.logger.error("ERROR ::: #{ex.message}")
        add_notification_text item
        break
      rescue Helpdesk::Utils::Attachment::ExtensionError => ex
        Rails.logger.error("ERROR ::: #{ex.message}")
        add_notification_text(item, ex) unless notification_added
        notification_added = true
        next
      rescue Exception => e
        Rails.logger.error("Error while processing attachments :: #{e.message}")
        break
      end
    end
    item.header_info = {content_ids: content_id_hash} unless content_id_hash.blank?
    return attachments.concat(inline_attachments) if item.is_a?(Itil::Note)
    return attachments, inline_attachments
  end

  def show_quoted_text(text, address, plain=true)
    return text if text.blank?
    Timeout.timeout(LARGE_TEXT_TIMEOUT) do
      regex_arr = get_quoted_text_regex_array address
      
      tl = text.length

      #calculates the matching regex closest to top of page
      index = regex_arr.inject(tl) do |min, regex|
        val = text.index(regex)
        ((val or tl) < min) ? (val or tl) : min
      end
      
      original_msg = text[0, index]
      old_msg = text[index, tl]
      
      return  {body: original_msg, full_text: text } if plain
      #Sanitizing the original msg   
      unless original_msg.blank?
        sanitized_org_msg = Nokogiri::HTML(original_msg).at_css("body")
        unless sanitized_org_msg.blank?
          original_msg = sanitized_org_msg.inner_html
        end
      end
      #Sanitizing the old msg   
      unless old_msg.blank?
        sanitized_old_msg = Nokogiri::HTML(old_msg).at_css("body")
        unless sanitized_old_msg.blank? 
          remove_survey_div(sanitized_old_msg) unless plain
          old_msg = sanitized_old_msg.inner_html
        end
      end
        
      full_text = original_msg
      unless old_msg.blank?

       full_text = "#{full_text}<div class='freshdesk_quote'> \
       <blockquote class='freshdesk_quote'>#{old_msg}</blockquote></div>"
      end 
      {body: original_msg,full_text: full_text}  #temp fix made for showing quoted text in incoming conversations
    end
    rescue => e
      email_processing_log "Exception in show_quoted_text , message :#{e.message} - #{e.backtrace}"
    return {body: text,full_text: text}
  end

  def get_quoted_text_regex_array address
    [
      Regexp.new("From:\\s*#{Regexp.escape(address)}", Regexp::IGNORECASE),
      Regexp.new("<#{Regexp.escape(address)}>", Regexp::IGNORECASE),
      Regexp.new("#{Regexp.escape(address)}\\s+wrote:", Regexp::IGNORECASE),   
      # comment out due to process looping for large size emails
      # Regexp.new("\\n.*.\\d.*.\\n?#{Regexp.escape(address)}"),
      Regexp.new("<div>\\n<br>On.*?wrote:"), #iphone
      Regexp.new("On.*?wrote:"),
      Regexp.new("-+original\\s+message-+\\s*", Regexp::IGNORECASE),
      Regexp.new("from:\\s*", Regexp::IGNORECASE)
    ]
  end


  def from_fwd_emails?(ticket,from_email)
    cc_email_hash_value = ticket.cc_email_hash
    unless cc_email_hash_value.nil? || cc_email_hash_value[:fwd_emails].nil?
      cc_email_hash_value[:fwd_emails].any? {|email| email.include?(from_email[:email].downcase) }
    else
      false
    end
  end

  def fwd_cc_enabled?
    @fwd_cc ||= $redis_others.get((Itil::RedisKeys::ADD_FWD_CC % {account_id: Account.current.id}))
  end

  def from_fwd_cc_recipients?(ticket, from_email)
    cc_email_hash_value = ticket.cc_email_hash
    return false unless cc_email_hash_value.present? && cc_email_hash_value[:fwd_cc].present? && fwd_cc_enabled?
    cc_email_hash_value[:fwd_cc].any? { |email| email.include?(from_email[:email].downcase) }
  end

  def includes_requester?(ticket, from_email)
    return false unless fwd_cc_enabled?
    get_email_array(params[:cc]).include?(ticket.requester.email) || from_email[:email].downcase == ticket.requester.email
  end

  def ticket_cc_emails_hash(ticket, note)
    cc_email_hash_value = ticket.cc_email_hash.nil? ? Helpdesk::Ticket.default_cc_hash : ticket.cc_email_hash
    cc_emails_val =  parse_all_cc_emails(ticket.account.kbase_email, ticket.account.support_emails)
    cc_emails_val.delete_if{|email| (email == ticket.requester.email)}
    reply_type = in_reply_to.to_s.include?("notification.#{AppConfig['base_domain'][Rails.env]}") ? :notification : :default
    add_to_reply_cc(cc_emails_val, ticket, note, cc_email_hash_value, reply_type)
    cc_email_hash_value[:cc_emails] = cc_emails_val | cc_email_hash_value[:cc_emails].compact.collect! {|x| (parse_email x)[:email]}
    cc_email_hash_value
  end

  def permissible_ccs(user, cc_emails, account)
    cc_emails, params[:dropped_cc_emails] = fetch_permissible_cc(user, cc_emails, account)
    cc_emails
  end

  def set_note_source(user, ticket)
    agent_requester_behaviour_change_enabled = MemoizeUntil.min(:agent_requester_behaviour_change) { BaseRedis.smembers(Redis::RedisKeys::AGENT_REQUESTER_BEHAVIOUR_CHANGE) }.include?(Account.current.id.to_s)
    Helpdesk::Note::SOURCE_KEYS_BY_TOKEN["note"] unless user.customer? || (agent_requester_behaviour_change_enabled && ticket.requesters_list.include?(user.id))
  end

  def remove_survey_div parsed_html
    survey_div = parsed_html.css("div[title='freshdesk_satisfaction_survey']")
    survey_div.remove unless survey_div.blank?
    parsed_html.css('table').each { |table| table.remove if table.css('a').any? { |a| ::Csat::SurveyTrigger.match_survey(a['href']) } } if Account.current.csat_survey_serv?
    survey_monkey_div = parsed_html.search('//a[(starts-with(@href, "https://www.surveymonkey.com/r"))]')
    survey_monkey_div.remove unless survey_monkey_div.blank?
    parsed_html
  end

  def cleansed_html(ticket_create = false)
    if (params[:cleanse_done].nil? or params[:cleanse_done].to_s.downcase == "false")
      @cleaned_html_body ||= begin
        result = nil
        if (!params[:sanitize_done].nil? && params[:sanitize_done].to_s.downcase == "true")
          result = params[:html]
        else
          begin
          cleansed_html = run_with_timeout(HtmlSanitizerTimeoutError) {
            params[:html] = Nokogiri::HTML(params[:html]).to_html
            # TODO - will clean up IMAGE_RELAXED as part of https://freshworks.freshrelease.com/ws/FS/tasks/FS-48373
            sanitize_method = ticket_create ? :sanitize_body : :clean
            result = Helpdesk::HtmlSanitizer.public_send(sanitize_method, params[:html])
            result = Nokogiri::HTML.parse(result).css('body').inner_html
          }
          rescue SystemStackError => e
            result = handle_system_stack_error e
          end
        end
        result
      end
    else
      params[:html]
    end
  end

  def get_content_ids
    content_ids = {}
    split_content_ids = params["content-ids"].tr("{}\\\"","").split(",")   
    split_content_ids.each do |content_id|
      split_content_id = content_id.split(":")
      content_ids[split_content_id[1]] = split_content_id[0]
    end
    content_ids  
  end

  def add_notification_text(item, exception = nil)
    if exception.class.eql?(Helpdesk::Utils::Attachment::ExtensionError)
      message = attachment_extension_message
    else
      message = attachment_exceeded_message(AccountConstants.max_attachment_size_limit.megabyte)
    end

    notification_text = "\n#{message}"
    notification_text_html = Helpdesk::HtmlSanitizer.clean(content_tag(:div, message, class: "attach-error"))
    if item.is_a?(Helpdesk::Ticket)
      item.description << notification_text
      item.description_html << notification_text_html
    elsif item.is_a?(Helpdesk::Note)
      item.body << notification_text
      item.body_html << notification_text_html
    elsif item.is_a?(Itil::Note)
      item.body_html << notification_text_html
    end
  end

  # Retaining build_attachments method for itil modules
  def build_attachments(mod, note)
    attachments = []
    inline_attachments = []
    content_id_hash = {}
    inline_count = 0
    notification_added = false
    content_ids = params["content-ids"].nil? ? {} : get_content_ids
   
    attachment_info = JSON.parse(params["attachment-info"]) if params["attachment-info"]
    params[:attachments].to_i.times do |i|
    description = content_ids["attachment#{i+1}"] ? "content_id" : ""
      begin
        if params["attachment#{i+1}"].nil?
          Rails.logger.info("Create attachment skipped for attachment#{i+1} Reason : Attachment object is nil")
          next
        end
        created_attachment = {content: params["attachment#{i+1}"], description: description}
        created_attachment = create_attachment_from_params(note, created_attachment,
          (attachment_info.present? ? attachment_info["attachment#{i+1}"] : nil),"attachment#{i+1}")
      rescue HelpdeskExceptions::AttachmentLimitException => ex
        Rails.logger.error("ERROR ::: #{ex.message}")
        add_notification_text note
        break
      rescue Helpdesk::Utils::Attachment::ExtensionError => ex
        Rails.logger.error("ERROR ::: #{ex.message}")
        add_notification_text(note, ex) unless notification_added
        notification_added = true
        next
      rescue Exception => e
        Rails.logger.error("Error while adding item attachments for ::: #{e.message}")
        break
      end
      file_name = created_attachment.content_file_name
      unique_file_name = file_name + "#{i}"
      if content_ids["attachment#{i+1}"]
        content_id_hash[unique_file_name] = content_ids["attachment#{i+1}"]
        created_attachment.description = "content_id"
      end
    end
    note.header_info = {content_ids: content_id_hash} unless content_id_hash.blank?
  end

  def from_filtered_domain?
    if @email_data_hash[:account].features_included?(:domain_filter)
      domain_filter_key = DOMAIN_FILTERS % {account_id: @email_data_hash[:account].id}
      alerts_redis_smembers(domain_filter_key).any? { |domain| domain.casecmp?(@email_data_hash[:from_email][:domain]) }
    end
  end

  def can_be_added_to_ticket?(ticket, user, from_email={})
    @email_data_hash[:can_be_added] = ticket and  ticket.visible? and
      ((user && ((user.agent? && !user.deleted?) or
        (ticket.requester.email and ticket.requester.email.include?(user.email)) or
        (user.shared_ticket?(ticket)) or
        (in_cc?(user,ticket)))) or
      (from_email[:email].casecmp?(ticket.sender_email)) or
      ticket.included_in_cc?(from_email[:email]) or
      ticket.included_in_private_note_emails?(from_email[:email]) or
      belong_to_same_company?(ticket,user) or
      (user and 
        check_for_approvers?(ticket,user)) or
      from_filtered_domain?)
  end

  def can_be_approved_or_rejected?(from_email)
    send_approval_status and return if @approval.approval_status != Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
    send_approval_status(false) and return unless @approval.member.email.casecmp?(from_email) or @approval.delegatee&.email&.casecmp?(from_email)
    true
  end

  def check_for_approvers?(ticket, user)
    (ticket && ticket.service_request? && ticket.cc_email && ticket.cc_email[:approvers_emails].to_a.include?(user.email))
  end

  def can_be_added_to_module?(mod, user)
    @email_data_hash[:can_be_added] = mod and
      (user and ((user.agent? && !user.deleted?) or
      (mod.requester.email and mod.requester.email.include?(user.email)) or
      (mod.is_a?(Itil::Change) && !user.deleted?)))
  end
  
  def in_cc?(user,ticket)
    user.emails.each do |email|
      return true if ticket.included_in_cc?(email)
    end
    false
  end

  def belong_to_same_company?(ticket,user)
    ticket.department_id and user and user.departments.include?(ticket.department)
  end

  def add_fwd_cc(ticket)
    return if params[:cc].blank?
    ticket.cc_email_hash[:fwd_cc] ||= []
    ticket.cc_email_hash[:fwd_cc].concat(get_email_array(params[:cc])).uniq!
  end

  def private?(from_fwd_recipients, from_private_note_recipients, from_fwd_cc_recipients, user, ticket, from_email)
    (from_fwd_recipients && !includes_requester?(ticket, from_email)) || from_private_note_recipients || (from_fwd_cc_recipients && !includes_requester?(ticket, from_email)) || private_note_present?(in_reply_to) || private_note_present?(references) # checking includes_requester? for - even though the reply is from forward cc recipients if the rquester is a part of the conversations in cc we are forcefully adding it as a public note
  end

  def check_for_auto_responders(ticket)
    headers = params[:headers]
    if(!headers.blank? && ((headers =~ /Subject: \[Auto-Reply\]/i) || (headers =~ /Auto-Submitted: auto-(.)+/i) || (headers =~ /Precedence: auto_reply/) || (headers =~ /Precedence: (bulk|junk)/i)))
      ticket.skip_notification = true
    end
  end

  def check_support_emails_from(account, ticket, user, from_email)
    ticket.skip_notification = true if user && account.support_emails.any? {|email| email.casecmp(from_email[:email]) == 0}
  end

  def check_for_chat_scources(ticket,from_email)
    ticket.source = Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:chat] if Helpdesk::Ticket::CHAT_SOURCES.has_value?(from_email[:domain])
    if from_email[:domain] == Helpdesk::Ticket::CHAT_SOURCES[:snapengage]
      emailreg = Regexp.new(/\b[-a-zA-Z0-9.'’_%+]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,4}\b/)
      chat_email =  params[:subject].scan(emailreg).uniq[0]
      ticket.email = chat_email unless chat_email.blank? && (chat_email == "unknown@example.com")
    end
    ticket
  end

  def orig_email_from_text #To process mails fwd'ed from agents
    @orig_email_user ||= begin      
      content = params[:text] || cleansed_html
      content = content && content.gsub("\r\n", "\n")
      from_regex = "?:From\s?|De\s?|Desde\s?|Von\s?|Van\s?|Fra\s?"
      search_content = form_regex_for_fwd_email #to support forwarded emails in other languages
      if (content && (content =~ /^>*\s*\*?(#{from_regex}|#{search_content}):\*?\s*(.*)\s+<(.*)>\s*$/ or 
                            content =~ /^\s*\*?(#{from_regex}|#{search_content}):\*?\s(.*)\s+\[mailto:(.*)\]/ or  
                            content =~ /^>>>+\s(.*)\s+<(.*)>$/ ))
        name = $1
        email = $2
        if email =~ EMAIL_REGEX
         return { name: name, email: $1 }
        end
      end
      {}
    end
  end

  #sample redis value 'De|From' and regex would be /^>*\s*(?:From|De):\s*(.*)\s+<(.*)>$/
  def form_regex_for_fwd_email
    key = Redis::RedisKeys::FWD_EMAIL_LANGUAGE % {account_id: Account.current.id}
    get_others_redis_key(key).to_s
  end

  def encoded_display_id_regex account
    Regexp.new("\\[#{account.ticket_id_delimiter}#{TicketConstants.type_prefixes_for_regex}-([0-9]*)\\]", 'i')
  end

  def max_email_limit_reached? model_name, to_emails, cc_emails
    if model_name.eql?("Note")
      ((cc_emails.present? && (cc_emails.count >= TicketConstants.max_email_count)) || (to_emails.present? && (to_emails.count >= TicketConstants.max_email_count)))
    elsif model_name.eql?("Ticket")
      (cc_emails.present? && (cc_emails.count >= TicketConstants.max_email_count))
    end
  end

  def build_note_params ticket, from_email, user, from_fwd_recipients, body, body_html, full_text, full_text_html, cc_emails, private_conv, quoted_text
    note_params = {
      private: private_conv ? true : false,
      incoming: true,
      note_body_attributes: {
        body: body || "",
        body_html: body_html || "",
        full_text: full_text,
        full_text_html: full_text_html || ""
      },
      source: private_conv ? Helpdesk::Note::SOURCE_KEYS_BY_TOKEN["note"] : 0,
      user: user, #by Shan temp
      from_email: from_email[:email],
      to_emails: parse_to_emails,
      cc_emails: cc_emails,
      quoted_text_flag: quoted_text
    }
    note_params
  end

  def email_processing_log(msg, envelope_to_address = nil)
    msg = "#{msg}, account_id: #{Account.current.id}" if Account.current.present?
    msg = "#{msg}, envelope_to: #{envelope_to_address}" if envelope_to_address.present?
    Rails.logger.tagged(:EMAIL_PROCESSING_FAILURE) { Rails.logger.info(msg) }
  end 

  def print_spam_data(ticket)
    return unless @spam_data
    Rails.logger.info "a:#{Account.current.id},t:#{ticket.display_id},s:#{@is_spam},r:#{@spam_data['rules'].inspect},sc:#{@spam_data['score']}"
  end

  def mark_ticket_as_spam(ticket)
    return if params[:spam_done].nil? || params[:spam_done].to_s.downcase != "true"
    @spam_data = JSON.parse(params[:spam_info])
    @is_spam = @spam_data['is_spam'].eql?(true)
    workspace = ticket.workspace
    return unless workspace.email_spam_enabled_enabled?
    ticket.sds_spam_score = @spam_data['score']
    ticket.spam = @is_spam
  end

  def attachment_api_enabled?
    return @attachment_api_enabed if defined?(@attachment_api_enabed)
    @attachment_api_enabed = !params[:x_attachment_api_enabled].nil? && params[:x_attachment_api_enabled].to_s.downcase == "true"
  end

  def set_approval_status_and_remark(user, parsed_html)
    begin
      status, remark = approval_status, approval_remark(parsed_html)
      if Account.current.approvals_writes_to_service?
        send_approval_status(true, false) and return true if remark.blank? && status.eql?(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected])
        update_approval_via_service(@approval, status, remark, user)
      else
        @approval.remark = []
        @approval.approval_status = status
        # should not reject the approval when remark is blank
        send_approval_status(true, false) and return true if remark.blank? && status.eql?(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected])
        @approval.remark << [status.to_i, "#{remark}", Time.zone.now.to_i]
        @approval.remark.last << {delegatee_id: @approval.delegatee_id} if user.id.eql?(@approval.delegatee_id)
        @approval.last_reminded_at = nil
        @approval.save!
      end
    rescue => e
      NewRelic::Agent.notice_error(e)
      Rails.logger.error("Error while updating the approval through email for account #{Account.current.id}:: #{e.message}")
    end
  end

  def approval_status
    status = @approval_keyword.gsub(/[^A-Za-z]/, '').downcase
    EMAIL_APPROVAL_KEYWORDS[:approval].include?(status) ? Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved] : Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected]
  end

  def approval_remark(parsed_html)
    return approval_remark_from_jwt_algo if @approval_identifier_via_jwt_algo
    # Two regex were added as Outlook and Gmail's quoted text will be in different format.
    text = params[:text].strip.gsub(/\A[[:space:]]*/, '')
    tl = text.length
    remark_index = text.index(/On.*[\s\S]*?wrote:/) || text.index(/_+[\s\S]*?From:/) || tl

    if remark_index == tl
      text_msg_hash = run_with_timeout(NokogiriTimeoutError) do
        show_quoted_text(text, @email_data_hash[:to_email][:email])
      end
      remark_index = text_msg_hash[:body].length if text_msg_hash.present? && text_msg_hash[:body].length <= remark_index
    end

    remark = text[0, remark_index]

    # temp fix for remark content as yahoo client does not have \n for second line
    start_index = @yahoo_class_msg.present? ? parsed_html.css("div[dir='ltr']")[0].text.gsub(/\A[[:space:]]*/, '').length : remark.index(/\n/)
    remark[start_index, remark.length]
  end

  def approval_content(parsed_html)
    @yahoo_class_msg = %w(yahoo.com myyahoo.com).include?(@email_data_hash[:from_email][:domain]) || parsed_html.at_css('div[class]')&.select { |x| x.to_s.include?('yahoo-style-wrap') }
    @yahoo_class_msg.present? ? parsed_html.css("div[dir='ltr']")[0]&.text&.gsub(/[^0-9A-Za-z]/, '') : params[:text].strip.split("\n")[0].strip.gsub(/[^A-Za-z]/, '')
  end

  def approval_identifier_present?(fd_approval_identifier, parsed_html)
    approval_span = fd_approval_identifier.presence || parsed_html.css("span[style]").select { |x| x.to_s.include?('fdaprvlid') }
    return false if approval_span.blank?
    account_identifier = approval_span.last.inner_html.split(":")
    return false if account_identifier[1] && !account_identifier[1].to_i.eql?(Account.current.id)
    approval_id = account_identifier.first.to_i
    # :nocov:
    @approval = Account.current.approvals_writes_to_service? ? fetch_approval_from_service(approval_id) : account.approvals.where(approvable_type: Itil::Approval::ITIL_APPROVABLES).by_service_id_or_id(id: approval_id).first
    # :nocov:
  end

  def send_approval_status(approval_access = true, remark_present = true)
    Itil::Notifier.send_with_sidekiq(:notify_approval_status, @approval, @email_data_hash[:to_email][:email], @email_data_hash[:from_email][:email], approval_access, remark_present, params[:message_id])
  end
end
