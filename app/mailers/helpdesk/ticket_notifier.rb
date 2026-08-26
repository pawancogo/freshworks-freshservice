# encoding: utf-8
class Helpdesk::TicketNotifier < ApplicationMailer
  include Helpdesk::NotifierFormattingMethods
  include EmailHelper
  include Va::EmailHelperMethods
  include Itil::RouteHelper
  include ParserUtil
  include Helpdesk::PrivateInlineAttachments
  extend Helpdesk::Utils::LocaleMethods

  layout "email_font"

  def self.notify_by_email(notification_type, ticket, comment = nil)
    begin
      escape_liquid_attributes_prev_val = ticket.escape_liquid_attributes
      ticket.escape_liquid_attributes = true if Account.current.itsm_ticket_subject_html_sanitize?
      e_notification = ticket.workspace.email_notifications.find_by(notification_type: notification_type)
      if e_notification.agent_notification?
        if [EmailNotification::NEW_TICKET, EmailNotification::TICKET_ASSIGNED_TO_GROUP].include?(notification_type)
          if notification_type == EmailNotification::NEW_TICKET
             all_agents = e_notification.agents
          elsif notification_type == EmailNotification:: TICKET_ASSIGNED_TO_GROUP
             tkt_grp = ticket.group
             all_agents = tkt_grp.present? ? (tkt_grp.observer_notification_enabled? ? tkt_grp.agents : tkt_grp.assignable_agent_groups.map(&:user)) : []
          end
          all_agents_email = all_agents.map(&:email)
          if ticket.account.features_included?(:dynamic_content)
            all_agents.group_by(&:language).each do |_language, agents|
              EmailHelper.batch_emails(agents.map(&:email)) do |batch_recepients|
                deliver_agent_notification(agents.first, batch_recepients, e_notification, ticket, comment, all_agents_email)
              end
            end
            deliver_agent_notification(nil, account_bcc_email(ticket), e_notification, ticket, comment, all_agents_email)  if ticket.workspace.bcc_email.present?
          else
            ## outgoing emails batched to 50
            EmailHelper.batch_emails(all_agents_email) do |batch_recepients|
              deliver_agent_notification(all_agents.first, batch_recepients, e_notification, ticket, comment, all_agents_email)
            end
          end
        else
          i_receips = ticket.responder.email unless ticket.responder.nil?
          deliver_agent_notification(ticket.responder, i_receips, e_notification, ticket, comment, i_receips)
          deliver_agent_notification(nil, account_bcc_email(ticket), e_notification, ticket, comment, i_receips) if ticket.workspace.bcc_email.present? && ticket.account.features_included?(:dynamic_content)
        end
      end

      if e_notification.requester_notification? and !ticket.out_of_office? and ticket.requester_has_email?
        # skip requestor notifications for "onboarding/offboarding" child tickets
        return if EmailNotification::NEW_TICKET == notification_type && (ticket.onboarding? || ticket.offboarding?) && ticket.minor_ticket? && (ticket.major_ticket.onboarding_request || ticket.major_ticket.offboarding_request)
        deliver_requester_notification(ticket.requester, ticket.from_email, e_notification, ticket, comment, [ticket.from_email])
        deliver_requester_notification(nil, account_bcc_email(ticket), e_notification, ticket, comment, [ticket.from_email]) if ticket.workspace.bcc_email.present? && ticket.account.features_included?(:dynamic_content)
      end
    ensure
      ticket.escape_liquid_attributes = escape_liquid_attributes_prev_val
    end
  end

  def self.notify_sharers(notification_type, ticket, status_approval = nil, current_user_id = nil)
    return if ticket.cc_emails.blank?
    shared_users = Account.current.users.where(email: ticket.cc_emails)
    shared_users = shared_users.where.not(id: current_user_id) if current_user_id.present?
    notify_sharers_by_email(notification_type, ticket, shared_users, status_approval)
  ensure
    I18n.locale = I18n.default_locale
    return nil
  end

  def self.notify_sharers_by_email(notification_type, ticket, shared_users, status_approval = nil, user_performed = nil)
    begin
      escape_liquid_attributes_prev_val = ticket.escape_liquid_attributes
      ticket.escape_liquid_attributes = true if Account.current.itsm_ticket_subject_html_sanitize?
      e_notification = ticket.workspace.email_notifications.find_by(notification_type: notification_type)
      return if e_notification.blank? || !e_notification.requester_notification?

      all_sharers_emails = shared_users.map(&:email)
      shared_users.group_by(&:language).each do |_language, sharers|
        EmailHelper.batch_emails(sharers.map(&:email)) do |batch_recepients|
          notify_approval_process(sharers.first, e_notification, ticket, all_sharers_emails, status_approval) and return if notification_type == EmailNotification::SERVICE_REQUEST_APPROVED_OR_REJECTED_CC
          deliver_requester_notification(sharers.first, batch_recepients, e_notification, ticket, nil, all_sharers_emails, user_performed)
        end
      end
    ensure
      ticket.escape_liquid_attributes = escape_liquid_attributes_prev_val
    end
  end

  def self.notify_approval_process(user, e_notification, ticket, all_sharers_emails, status_approval)
    begin
      escape_liquid_attributes_prev_val = ticket.escape_liquid_attributes
      ticket.escape_liquid_attributes = true if Account.current.itsm_ticket_subject_html_sanitize?
      status = Itil::Approval.translate_status_by_key(ticket.approval_status, user.language)
      subject, content = e_notification.get_requester_template(user)
      status_approval = Itil::Notifier.approval_placeholder_data(approval: status_approval, fields: Itil::Notifier::APPROVAL_TEMPLATE_DATA.keys, subject: subject, content: content) if Itil::Notifier.fetch_approval_placeholder_data?(ticket)
      email_body = {"ticket" => ticket, 'approval' => status_approval,
                    'comment' => nil, 'service_request_approval' => status, 'service_desk_name' => ticket.account.portal_name}
      a_template = Liquid::TemplateWrapper.parse(content)
      a_s_template = Liquid::TemplateWrapper.parse(subject)
      template_metadata =
        if Account.current.multiple_portals_itsm_enabled?
          WorkspaceStrategies::Helpers::PlaceholderMethods.fetch(
            'resolve_template_metadata',
            nil,
            resolution_type: :requester,
            requester: ticket.requester,
            workspace: ticket.workspace,
            source_portal: ticket.try(:source_portal),
            entity: ticket
          )
        else
          {}
        end
      params = {
        mod: ticket,
        recipients: all_sharers_emails,
        email_body: a_template.render(email_body, **template_metadata),
        subject: a_s_template.render(email_body, **template_metadata)
      }
      params[:ticket_display_id] = ticket.display_id
      params[:notification_type] = e_notification.notification_type
      params[:attachment] = ticket.attachment_list({ attachments: true, item_attachments: true }) if content.match?('{{include_attachments}}')

      Itil::Notifier.email_notification(params).deliver_custom
    ensure
      ticket.escape_liquid_attributes = escape_liquid_attributes_prev_val
    end
  end

  def self.deliver_agent_notification(agent, receips, e_notification, ticket, comment, to_emails)
    return if receips.blank?
    set_user_locale agent

    agent_template = e_notification.get_agent_template(agent)
    agent_plain_template = e_notification.get_agent_plain_template(agent).gsub("{{ticket.description}}", "{{ticket.description_text}}").gsub("{{ticket.satisfaction_survey}}", "{{ticket.preview_survey}}")

    render_hash = {'ticket' => ticket, 'service_desk_name_source' => { entity: ticket, recipient: agent }, 'comment' => comment, 'approval' => ticket.get_final_approval}
    template_metadata = WorkspaceStrategies::Helpers::PlaceholderMethods.fetch('resolve_template_metadata', agent)

    # rubocop:disable Cop/CopDisableFinder, Rails/OutputSafety
    a_template = Liquid::TemplateWrapper.parse(agent_template.last.gsub("{{ticket.satisfaction_survey}}", "{{ticket.preview_survey}}"))
    html_version = a_template.render(MobileFooterUrlEmailNotifications.construct_mobile_url(render_hash, e_notification.notification_type, recipient: agent), **template_metadata).html_safe

    a_plain_template = Liquid::TemplateWrapper.parse(agent_plain_template)
    plain_version = a_plain_template.render(MobileFooterUrlEmailNotifications.construct_mobile_url(render_hash, e_notification.notification_type, recipient: agent), **template_metadata).html_safe

    # rubocop:enable Cop/CopDisableFinder, Rails/OutputSafety
    a_s_template = Liquid::TemplateWrapper.parse(agent_template.first)
    params = {
      ticket: ticket,
      notification_type: e_notification.notification_type,
      receips: to_emails,
      email_body_plain: plain_version,
      email_body_html: html_version,
      subject: a_s_template.render(render_hash, **template_metadata),
      smtp_envelope_to: receips
    }
     params[:attachments] = sending_attachments_as_such(agent_template, ticket,comment)
     params[:note_id] = comment.id unless (comment.nil?)
     email_notification(params).deliver_custom
   ensure
     I18n.locale = I18n.default_locale
   end

  def self.deliver_requester_notification(requester, receipes,  e_notification, ticket, comment, to_emails, user_performed = nil)
    d_template = e_notification.dynamic_notification_templates.requester_template.active.for_language(requester.language) if requester
    set_user_locale(d_template.present? ? requester : Account.current)
    requester_template = e_notification.get_requester_template(requester)
    requester_plain_template = e_notification.get_requester_plain_template(requester)
    r_template = Liquid::TemplateWrapper.parse(requester_template.last.gsub("{{ticket.status}}", "{{ticket.requester_status_name}}").gsub("{{ticket.satisfaction_survey}}", "{{ticket.preview_survey}}"))
    r_plain_template = Liquid::TemplateWrapper.parse(requester_plain_template.gsub("{{ticket.status}}", "{{ticket.requester_status_name}}").gsub("{{ticket.description}}", "{{ticket.description_text}}").gsub("{{ticket.satisfaction_survey}}", "{{ticket.preview_survey}}"))
    r_s_template = Liquid::TemplateWrapper.parse(requester_template.first.gsub("{{ticket.status}}", "{{ticket.requester_status_name}}"))
    ml_suggestions_subject_indication = ""
    if Account.current.email_bot_enabled? && ticket.source == TicketConstants::SOURCE_KEYS_BY_TOKEN[:email] && e_notification.notification_type && e_notification.notification_type == EmailNotification::NEW_TICKET
      sas_details = FetchSolutionFromMl.append_solution_articles(ticket)
      if sas_details && requester_template[1].include?("solution_url")
        view = ActionView::Base.with_empty_template_cache.new(ActionView::LookupContext.new('app/views/helpdesk/ticket_notifier'), {},  ActionController::Base.new)
        article_ids = sas_details.map(&:first)
        solution_articles = Account.current.solution_articles.where(id: article_ids).limit(3)
        solution_articles_json = Solution::ArticleBlueprint.render_as_json(solution_articles, view: :sas_email, article_ids: article_ids, ticket_id: ticket.display_id)
        solution_url = view.render(template: '_solution_article_suggestion', locals: { articles: solution_articles_json }) # portal url resolution not done for solution articles
        ml_suggestions_subject_indication = $redis_others.get(Redis::RedisKeys::SAS_INDICATION_MESSAGE).to_s
      end 
    end

    render_hash = {'ticket' => ticket, 'service_desk_name_source' => { entity: ticket }, 'comment' => comment,
                    'solution_url' => solution_url, 'approval' => ticket.get_final_approval}
    resolved_recipient_type = (requester.present? && !e_notification.cc_notification?) ? :requester : :non_user
    template_metadata =
    if Account.current.multiple_portals_itsm_enabled?
      WorkspaceStrategies::Helpers::PlaceholderMethods.fetch(
        'resolve_template_metadata',
        requester,
        resolution_type: resolved_recipient_type,
        requester: ticket.requester,
        workspace: ticket.workspace,
        source_portal: ticket.try(:source_portal),
        entity: ticket
      )
    else
      {}
    end
    if user_performed.present?
      user_performed.system_user? ? (render_hash['sharer_name'] = I18n.t('mailer_notifier.user_notifications.automation_rule')) : (render_hash['sharer_name'] = user_performed.name)
    end

    # rubocop:disable Cop/CopDisableFinder, Rails/OutputSafety
    html_version = r_template.render(MobileFooterUrlEmailNotifications.construct_mobile_url(render_hash, e_notification.notification_type, false, recipient: requester), **template_metadata).html_safe
    plain_version = r_plain_template.render(MobileFooterUrlEmailNotifications.construct_mobile_url(render_hash, e_notification.notification_type, false, recipient: requester), **template_metadata).html_safe
    # rubocop:enable Cop/CopDisableFinder,Rails/OutputSafety
    params = {
      ticket: ticket,
      notification_type: e_notification.notification_type,
      receips: to_emails,
      email_body_plain: plain_version,
      email_body_html: html_version,
      subject: ml_suggestions_subject_indication + r_s_template.render(render_hash, **template_metadata),
      smtp_envelope_to: receipes
    }
    # can we resolve based on recipient if to_emails.count is 1
    params[:email_type] = EmailHelper::SYSTEM if user_performed.present? && user_performed.system_user?

    if(e_notification.notification_type == EmailNotification::NEW_TICKET and ticket.source == TicketConstants::SOURCE_KEYS_BY_TOKEN[:phone])
      params[:attachments] = ticket.attachment_list({ attachments: true, item_attachments: true })
      params[:cloud_files] = ticket.attachment_list({ cloud_files: true, item_cloud_files: true })
    else
      params[:attachments] = sending_attachments_as_such(requester_template, ticket, comment)

    end
    params[:note_id] = comment.id unless comment.nil?
    VirtualAgent::Metrics.new(type: 'email_bot', params: nil, source: :freshservice).call if sas_details.present?
    email_notification(params).deliver_custom and return
  ensure
    I18n.locale = I18n.default_locale
  end

  def self.send_cc_email(ticket,options={})
    begin
      escape_liquid_attributes_prev_val = ticket.escape_liquid_attributes
      ticket.escape_liquid_attributes = true if Account.current.itsm_ticket_subject_html_sanitize?
      return if spammer?(identifier: ticket.account.id, model: ticket, email_attributes: [:cc_email], email_sub_attribute: :tkt_cc)
      e_notification = ticket.workspace.email_notifications.find_by(notification_type: EmailNotification::NEW_TICKET_CC)
      return unless e_notification.requester_notification?
      ActionMailer::Base.set_email_config ticket.reply_email_config
      params = {
        ticket:       ticket,
        attachments:  ticket.attachment_list({ attachments: true, item_attachments: true }),
        cloud_files:  ticket.cloud_files
      }

      headers = {
        :from                           => ticket.friendly_reply_email,
        "Reply-to"                      => "#{ticket.friendly_reply_email}",
        "Message-ID"                    => "<#{Mail.random_tag}.#{::Socket.gethostname}@notification.#{AppConfig['base_domain'][Rails.env]}>"
      }
      headers["X-EMAIL-TYPE"] = options[:email_type] if options[:email_type]
      ticket_cc_and_comment(Array(options[:cc_emails]), e_notification, headers, params)
    ensure
      ticket.escape_liquid_attributes = escape_liquid_attributes_prev_val
    end
  end

  def self.send_sharer_email(options)
    shared_ticket = Account.current.tickets.find_by(id: options[:ticket_id])
    user_performed = Account.current.all_users.where(deleted: false).find_by(id: options[:user_id])
    return nil if shared_ticket.blank? || user_performed.blank?
    ActionMailer::Base.set_email_config shared_ticket.reply_email_config
    e_notification = shared_ticket.workspace.email_notifications.find_by(notification_type: EmailNotification::TICKET_SHARED_CC)
    return if e_notification.blank? || !e_notification.requester_notification?
    users = Account.current.users.where(id: options[:shared_user_ids])
    notify_sharers_by_email(EmailNotification::TICKET_SHARED_CC, shared_ticket, users, nil, user_performed)
  ensure
    I18n.locale = I18n.default_locale
    return nil
  end

  def self.notify_admin_for_invalid_domain(options)
    @account = Account.current
    params = {}
    params[:sender_email] = options[:sender_email]
    params[:portal_email] = options[:portal_email]
    params[:ws_id] = options[:ws_id]
    params[:header_subject_key] = 'mailer_notifier_subject.ticket_not_created_invalid_domain'
    params[:render_file] = 'invalid_domain_admin_notification.html'
    ignorable_emails = @account.get_ignorable_support_emails
    admin_users = admin_users_for_ticket_failure_notification(options[:ws_id]).select(:id, :email, :language, :name)
    admin_users = admin_users.reject { |user| ignorable_emails.include?(user.email.downcase) }
    admin_users.group_by(&:language).each do |language, users|
      params[:user_language] = language
      recipients = users.map(&:email)
      EmailHelper.batch_emails(recipients) do |batch_receips|
        contact_code_notification(params, batch_receips).deliver_custom
      end
    end
  ensure
    I18n.locale = I18n.default_locale
    return nil
  end

  def notify_sender_for_invalid_domain(options)
    @account = Account.current
    @sender_email = options[:sender_email]
    @portal_email = options[:portal_email]
    return if @account.get_ignorable_support_emails.include?(@sender_email.downcase)
    headers = {
        to: options[:sender_email],
        from: options[:portal_email],
        sent_on: Time.zone.now,
        "Auto-Submitted": "auto-generated",
        "X-Auto-Response-Suppress": "DR, RN, OOF, AutoReply",
        "Message-ID": "<#{Mail.random_tag}.#{::Socket.gethostname}@#{MailboxConstants::EMAIL_TICKET_CREATION_FAILURE_NOTIF_DOMAIN}>"
      }
    I18n.locale = Account.current.language
    headers[:subject] = I18n.t('mailer_notifier_subject.invalid_domain_sender_subject')
    mail(headers) do |part|
      part.html { render 'invalid_domain_sender_notification', formats: [:html] }
    end
  ensure
    I18n.locale = I18n.default_locale
    return nil
  end

  def self.notify_admin_looping_issue(options)
    @account = Account.current
    params = {}
    params[:sender_email] = options[:sender_email]
    params[:portal_email] = options[:portal_email]
    params[:ws_id] = options[:ws_id]
    params[:header_subject_key] = 'mailer_notifier_subject.ticket_not_created'
    params[:render_file] = 'looping_issue_admin_notification.html'
    ignorable_emails = @account.get_ignorable_support_emails
    admin_users = admin_users_for_ticket_failure_notification(options[:ws_id]).select(:id, :email, :language, :name)
    admin_users = admin_users.reject { |user| ignorable_emails.include?(user.email.downcase) }
    admin_users.group_by(&:language).each do |language, users|
      params[:user_language] = language
      recipients = users.map(&:email)
      EmailHelper.batch_emails(recipients) do |batch_receips|
        contact_code_notification(params, batch_receips).deliver_custom
      end
    end
  ensure
    I18n.locale = I18n.default_locale
    return nil
  end

  def self.ticket_cc_and_comment(cc_emails, e_notification, headers, params)
    cc_emails, db_users, non_db_users_email = Itil::Notifier.get_recipients(params[:ticket], cc_emails)
    return if cc_emails.blank?
    params[:notification_type] = e_notification.notification_type
    params[:template_metadata] = resolve_ticket_cc_template_metadata(params[:ticket])
    db_users.group_by(&:language).each do |language, users|
      recipients = users.map(&:email)
      headers[:to] = cc_emails
      params[:content] = set_subject_and_content(users.first, params[:ticket], params[:note], e_notification, headers, params[:template_metadata])
      EmailHelper.batch_emails(recipients) do |batch_receips|
        cc_and_comment_email(headers, batch_receips, params).deliver_custom
      end
    end
    if non_db_users_email.present?
      headers[:to] = cc_emails
      params[:content] = set_subject_and_content(nil, params[:ticket], params[:note], e_notification, headers, params[:template_metadata])
      EmailHelper.batch_emails(non_db_users_email) do |batch_receips|
        cc_and_comment_email(headers, batch_receips, params).deliver_custom
      end
    end
    # since already delivered, need to return nil
    return nil
  end

  def self.resolve_ticket_cc_template_metadata(ticket)
    return {} unless Account.current&.multiple_portals_itsm_enabled?

    WorkspaceStrategies::Helpers::PlaceholderMethods.fetch(
      'resolve_template_metadata',
      nil,
      resolution_type: :requester,
      requester: ticket.requester,
      workspace: ticket.workspace,
      source_portal: ticket.try(:source_portal),
      entity: ticket
    )
  end
  
  def self.notify_comment(ticket, note , reply_email, options={})
    begin
      escape_liquid_attributes_prev_val = ticket.escape_liquid_attributes
      ticket.escape_liquid_attributes = true if Account.current.itsm_ticket_subject_html_sanitize?
      email_config = (note.account.email_configs.find_by(id: note.email_config_id) || ticket.reply_email_config)
      ActionMailer::Base.set_email_config email_config
      e_notification = ticket.workspace.email_notifications.find_by(notification_type: EmailNotification::PUBLIC_NOTE_CC)
      return unless e_notification.requester_notification?
      params = {
        ticket: ticket,
        note: note,
        attachments: note.all_attachments
      }
      headers = {
        :from                           => reply_email,
        "Reply-to"                      => "#{reply_email}",
      }

      ticket_cc_and_comment(options[:notify_emails], e_notification, headers, params)
    ensure
      ticket.escape_liquid_attributes = escape_liquid_attributes_prev_val
    end
  end

  def email_notification(params)
    ActionMailer::Base.set_email_config params[:ticket].reply_email_config

    headers = {
      :subject                   => CGI.unescapeHTML(params[:subject]),
      :to                        => params[:receips],
      :from                      => params[:ticket].friendly_reply_email,
      :bcc                       => Helpdesk::TicketNotifier.account_bcc_email(params[:ticket]),
      "Reply-to"                 => "#{params[:ticket].friendly_reply_email}", 
      "Message-ID"               => "<#{Mail.random_tag}.#{::Socket.gethostname}@notification.#{AppConfig['base_domain'][Rails.env]}>",
      "Auto-Submitted"           => "auto-generated", 
      "X-Auto-Response-Suppress" => "DR, RN, OOF, AutoReply", 
      :sent_on                   => Time.now
    }

    build_references(params[:ticket], headers)
    email_type_text = get_notification_type_text(params[:ticket].account, params[:notification_type])
    headers.merge!(make_header(email_type_text, params[:ticket].account_id, params[:email_type] || NOTIFICATION, params[:ticket].display_id,
                                params[:note_id], params[:ticket].source))
    @ticket              = params[:ticket] 
    @body                = params[:email_body_plain]
    @body_html           = generate_body_html(params[:email_body_html])
    @body_html           = update_text(@body_html) if Account.current.features_included?(:private_inline)
    @cloud_files         = params[:cloud_files]
    @account             = params[:ticket].account
    if Account.current.csat_survey_serv?
      @body_html = ::Csat::SurveyTrigger.remove_csat_survey_block(@body_html)
      @body_html = ::Csat::SurveyTrigger.get_survey_embed_content(@body_html, ::Csat::SurveyMatcher.survey_email_embed_code(ticket: @ticket)) if ::Csat::SurveyTrigger.match_survey(@body_html)
    else
      @placeholder_token   = Survey.extract_token(@body_html)
      if @placeholder_token.present?
        @survey = Survey.matching_survey(@ticket, Survey::PLACE_HOLDER)
        survey_result    = SurveyResult.create_for_place_holder(@survey, @ticket) if @survey
        @jwt_token       = survey_result.generate_survey_token if survey_result
        if @jwt_token
          @body_html.gsub!(@placeholder_token[1], @jwt_token)
          @body.gsub!(@placeholder_token[1], @jwt_token)
        end
        @jwt_token = nil
      else
        @survey = Survey.matching_survey(@ticket, params[:notification_type])
        survey_result    = SurveyResult.create_for_notification(@survey, @ticket, params[:notification_type]) if @survey
        @jwt_token       = survey_result.generate_survey_token if survey_result
      end
    end
    @surveymonkey_survey = Integrations::SurveyMonkey.survey_for_notification(params[:notification_type], params[:ticket])

    params[:attachments].each do |a|
      attachments[a.content_file_name] = {
        :mime_type => a.content_content_type,
        :content => Paperclip.io_adapters.for(a.content).read
      } 
    end if params[:attachments].present?

    message = mail(headers) do |part|
      part.text { render "email_notification", formats: [:text] }
      part.html { render "email_notification", formats: [:html] }
    end
    #only emails set in smtp_envelope_to recieves an email
    if @account.features_included?(:dynamic_content) && params[:smtp_envelope_to].present?
      message.smtp_envelope_to = params[:smtp_envelope_to]
    end
    message
  end

  def reply(ticket, note, options = {})
    validate_outgoing_emails(note)
    email_config = (note.account.email_configs.find_by(id: note.email_config_id) || ticket.reply_email_config)
    ActionMailer::Base.set_email_config email_config

    options = {} unless options.is_a?(Hash) 
    
    headers = {
      :subject                       => formatted_subject(ticket),
      :to                            => note.to_emails,
      :bcc                           => note.bcc_emails,
      :from                          => note.from_email,
      :sent_on                       => Time.now,
      "Reply-to"                     => "#{note.from_email}", 
      "Auto-Submitted"               => "auto-generated", 
      "X-Auto-Response-Suppress"     => "DR, RN, OOF, AutoReply"
    }
    build_references(ticket, headers)
    spam_args = {:identifier => note.account_id, :model => note}
    unless (options[:include_cc].blank?)
      headers[:cc] = note.cc_emails
    else
      spam_args[:email_attributes] = [:to_emails, :bcc_emails]
    end
    return if spammer?(spam_args)
    headers.merge!(make_header("reply", ticket.account_id, TRANSACTION, ticket.display_id, note.id, ticket.source))
    headers[:cc] = Itil::Notifier.parse_email_list(note.cc_emails) unless options[:include_cc].blank?
    set_reply_instances(note, ticket)
    #  survey links are not required while replying to private notes.
    if options[:include_survey_for_reply]
      Account.current.csat_survey_serv? ? handle_csat_survey_placeholders(note: note, options: options) : handle_satisfaction_survey_placeholders(note: note, options: options)
    end
    @include_quoted_text = options[:quoted_text]
    @surveymonkey_survey =  Integrations::SurveyMonkey.survey(options[:include_surveymonkey_link], ticket, note.user)

    update_reply_note_attachments_type(note)

    mail(headers) do |part|
      part.text { render "reply", formats: [:text] }
      part.html { render "reply", formats: [:html] }
    end
  end

  def validate_outgoing_emails(note)
    agent_requester_behaviour_change_enabled = MemoizeUntil.min(:agent_requester_behaviour_change) { BaseRedis.smembers(Redis::RedisKeys::AGENT_REQUESTER_BEHAVIOUR_CHANGE) }.include?(Account.current.id.to_s)
    return unless agent_requester_behaviour_change_enabled
    ignore_emails = note.account.all_email_configs.select("LOWER(reply_email) as reply_email, LOWER(to_email) as to_email").map { |e| [e.reply_email, e.to_email] }.flatten.compact.uniq
    note.cc_emails = get_email_array(note.cc_emails).reject { |cc_email| ignore_emails.include?(cc_email) }
    note.to_emails = get_email_array(note.to_emails).reject { |to_email| ignore_emails.include?(to_email) }
  end
  
  def forward(ticket, note, options={})
    validate_outgoing_emails(note)
    email_config = (note.account.email_configs.find_by(id: note.email_config_id) || ticket.reply_email_config)
    ActionMailer::Base.set_email_config email_config
    headers = {
      :subject                                => fwd_formatted_subject(ticket),
      :to                                     => Itil::Notifier.parse_email_list(note.to_emails) - [note.account.kbase_email],
      :cc                                     => Itil::Notifier.parse_email_list(note.cc_emails),
      :bcc                                    => Itil::Notifier.parse_email_list(note.bcc_emails),
      :from                                   => note.from_email,
      :sent_on                                => Time.now,
      "Reply-to"                              => "#{note.from_email}", 
      "Auto-Submitted"                        => "auto-generated", 
      "X-Auto-Response-Suppress"              => "DR, RN, OOF, AutoReply"
    }
    build_references(ticket, headers)
    return if spammer?({:identifier => note.account_id, :model => note})
    headers.merge!(make_header("forward", ticket.account_id, TRANSACTION, ticket.display_id, note.id, ticket.source))

    @ticket = ticket
    @body = note.full_text
    @cloud_files= note.cloud_files
    @body_html = generate_body_html(note.full_text_html)
    update_inline_body_html_content
    @account = note.account

    OpenTelemetry.tracer_provider.tracer.in_span("Custom/Helpdesk::TicketNotifier/read_binary_attachment") do
      note.all_attachments.each do |a|
        attachments[a.content_file_name] = {
          :mime_type => a.content_content_type, 
          :content => Paperclip.io_adapters.for(a.content).read
        }
      end
    end
    mail(headers) do |part|
      part.text { render "forward", formats: [:text] }
      part.html { render "forward", formats: [:html] }
    end
  end

  def cc_and_comment_email(headers, smtp_envelope_to, params)
    headers.merge!({
      :sent_on                        => Time.now,
      "Auto-Submitted"                => "auto-generated", 
      "X-Auto-Response-Suppress"      => "DR, RN, OOF, AutoReply"
    })
    build_references(params[:ticket], headers)
    email_type_text = get_notification_type_text(params[:ticket].account, params[:notification_type])
    headers.merge!(make_header(email_type_text, params[:ticket].account_id, nil, params[:ticket].display_id,
                                params[:note].try(:id), params[:ticket].source))
    render_hash = {"ticket" => params[:ticket], "service_desk_name_source" => { entity: params[:ticket] },
      "comment" => params[:note], "approval" => params[:ticket].get_final_approval}
    template_metadata = params[:template_metadata] || {}
    @body_html = Liquid::TemplateWrapper.parse(params[:content])
                                        .render(render_hash, **template_metadata)
                                        .html_safe # rubocop:disable Cop/CopDisableFinder, Rails/OutputSafety
    @body_html = update_text(@body_html) if Account.current.features_included?(:private_inline)
    @ticket = params[:ticket]
    @account = params[:ticket].account
    @cloud_files = params[:cloud_files]

    params[:attachments].each do |a|
      attachments[ a.content_file_name] = { 
        :mime_type => a.content_content_type, 
        :content => Paperclip.io_adapters.for(a.content).read
      }
    end
    mail(headers) do |part|
      part.text { render "email_notification", formats: [:text] }
      part.html { render "email_notification", formats: [:html] }
    end
    if @account.features_included?(:dynamic_content) && smtp_envelope_to.present?
      message.smtp_envelope_to = smtp_envelope_to
    end
  end

  def email_to_requester(ticket, content, sub = nil, from = nil, params = {})
    # portal resolution for urls in workflow action to be handled here
    from_config = from_email_config(from,ticket)
    ActionMailer::Base.set_email_config from_config
    from_email = from_config.get_friendly_email
    headers = {
      :subject                      => (sub.blank? ? formatted_subject(ticket) : sub),
      :to                           => ticket.from_email,
      :from                         => from_email,
      :sent_on                      => Time.now,
      "Reply-to"                    => "#{from_email}", 
      "Auto-Submitted"              => "auto-replied", 
      "X-Auto-Response-Suppress"    => "DR, RN, OOF, AutoReply"
    }
    build_references(ticket, headers)
    headers.merge!(make_header("Email to Requester", ticket.account_id, SYSTEM, ticket.display_id, nil, ticket.source))

    @ticket = ticket
    @body = Helpdesk::HtmlSanitizer.plain(content)
    @body_html = generate_body_html(content)
    @account = ticket.account
    include_attachments(params[:attachment]) if params[:attachment].present?
    mail(headers) do |part|
      part.text { @body }
      part.html { render "email_to_requester", formats: [:html] }
    end
  end

  def internal_email(ticket, receips, content, to_emails = [], sub = nil, email_type = nil, from = nil, bcc_emails = nil, cc_emails = nil, params = {})
    from_config = from_email_config(from,ticket)
    ActionMailer::Base.set_email_config from_config
    from_email = from_config.get_friendly_email
    if to_emails.blank?
      to_emails = receips
    end
    headers = {
      :subject                        => (sub.blank? ? formatted_subject(ticket) : sub),
      :to                             => to_emails,
      :from                           => from_email,
      :sent_on                        => Time.now,
      cc: cc_emails,
      bcc: bcc_emails,
      "Reply-to"                      => "#{from_email}",
      "Auto-Submitted"                => "auto-generated", 
      "X-Auto-Response-Suppress"      => "DR, RN, OOF, AutoReply"
    }
    build_references(ticket, headers)
    headers.merge!(make_header("Internal Email", ticket.account_id, email_type, ticket.display_id, nil, ticket.source))

    @ticket = ticket
    @body = Helpdesk::HtmlSanitizer.plain(content)
    @body_html = generate_body_html(content)
    @account = ticket.account
    include_attachments(params[:attachment]) if params[:attachment].present?
    message = mail(headers) do |part|
      part.text { @body }
      part.html { render "internal_email", formats: [:html] }
    end
    message.smtp_envelope_to = receips
    message
  end

  def contact_code_notification(params, batch_receips)
    @account = Account.current
    @sender_email = params[:sender_email]
    @portal_email = params[:portal_email]
    @email_config_url = params[:ws_id].present? ? "/ws/#{params[:ws_id]}/admin/email_configs" : "/admin/email_configs"
    headers = {
      to: batch_receips,
      from: @portal_email,
      sent_on: Time.zone.now,
      "Auto-Submitted": "auto-generated",
      "X-Auto-Response-Suppress": "DR, RN, OOF, AutoReply",
      "Message-ID": "<#{Mail.random_tag}.#{::Socket.gethostname}@#{MailboxConstants::EMAIL_TICKET_CREATION_FAILURE_NOTIF_DOMAIN}>"
    }
    I18n.locale = params[:user_language] || Account.current.language
    headers[:subject] = I18n.t(params[:header_subject_key], domain_name: parse_email_with_domain(@sender_email)[:domain].split('.').first)
    mail(headers) do |part|
      part.html { render params[:render_file].split('.').first, formats: [:html] }
    end
  end

  private

    def from_email_config(from,ticket)
      from.nil? ? ticket.reply_email_config : from
    end

    def set_reply_instances(note, ticket)
      @body = note.full_text
      @body_html = generate_body_html(note.full_text_html)
      update_inline_body_html_content
      set_reply_translated_instances(note) if note.conv_store_id
      @note = note
      @cloud_files = note.cloud_files
      @account = note.account
      @ticket = ticket
    end

    def update_inline_body_html_content
      @body_html = update_text(@body_html) if Account.current.features_included?(:private_inline)
    end

    def set_reply_translated_instances(note)
      @translated_body_html = generate_body_html(note.translated_body_html)
      @translated_lang = note.translated_lang
      @detected_lang = note.detected_lang
    end

    def update_reply_note_attachments_type(note)
      note.all_attachments.each do |att|
        next if !Account.current.old_sandbox? && att.attachable_type.eql?('Helpdesk::Note') && att.attachable.document? && att.requested_document_restricted? && att.attachable.notable.requester_id != att.attachable.requested_document.user_id
        attachments[att.content_file_name] = {
          mime_type: att.content_content_type,
          content: Paperclip.io_adapters.for(att.content).read
        }
      end
    end

    def handle_csat_survey_placeholders(note:, options: {})
      @body_html = ::Csat::SurveyTrigger.remove_csat_survey_block(@body_html)
      placeholder = ::Csat::SurveyTrigger.match_survey(@body_html)
      if placeholder
        email_embed_code = ::Csat::SurveyMatcher.survey_email_embed_code(ticket: @ticket, reply: true)
        note_body = note.note_body
        @body_html = note_body.full_text_html = ::Csat::SurveyTrigger.get_survey_embed_content(@body_html, email_embed_code)
        note_body.body_html = ::Csat::SurveyTrigger.get_survey_embed_content(note.body_html, email_embed_code)
        note_body.update_columns(body_html: note_body.body_html)
      else
        send_while = options[:send_survey] ? ::Csat::SurveyTrigger::SPECIFIC_EMAIL_RESPONSE : ::Csat::SurveyTrigger::ANY_EMAIL_RESPONSE
        @csat_survey_email_embed_content = ::Csat::SurveyMatcher.survey_email_embed_code(ticket: @ticket, note: note, send_while: send_while, reply: true)
      end
    end

    def handle_satisfaction_survey_placeholders(note:, options: {})
      @placeholder_token = Survey.extract_token(@body_html)
      if @placeholder_token.present?
        @survey = Survey.matching_survey(@ticket, Survey::PLACE_HOLDER)
        survey_result = SurveyResult.create_for_place_holder(@survey, @ticket) if @survey
        if survey_result
          @jwt_token = survey_result.generate_survey_token
          @body_html.gsub!(@placeholder_token[1], @jwt_token)
        end
      else
        send_while = options[:send_survey] ? Survey::SPECIFIC_EMAIL_RESPONSE : Survey::ANY_EMAIL_RESPONSE
        @survey = Survey.matching_survey(@ticket, send_while)
        survey_result = SurveyResult.create_for_reply(@survey, @ticket, note, options[:send_survey]) if @survey
        @jwt_token = survey_result.generate_survey_token if survey_result
      end
    end

    def self.account_bcc_email(ticket)
      ticket.workspace.bcc_email.split(",") if ticket.workspace.bcc_email.present?
    end

    def self.admin_users_for_ticket_failure_notification(workspace_id)
      workspace_ids = [workspace_id]
      workspace = Account.current.workspaces.visible.find_by(display_id: workspace_id)
      workspace_ids << Workspace::GLOBAL_WORKSPACE_DISPLAY_ID unless workspace.restricted?
      user_roles_condition = { user_roles: {role_id: Account.current.get_role_ids(:manage_email_settings), workspace_id: workspace_ids} }
      Account.current.get_admin_users(user_roles_condition).where(active: true, blocked: false)
    end

    def spammer?(args)
      (args[:model].account.created_at > 14.days.ago) && args[:model].account.subscription_from_cache.trial? && !BaseRedis::SpamWatcher.sismember?(Redis::RedisKeys::SPAM_WHITELISTED_ACCOUNTS, args[:model].account.id) &&
      SpamWatcher::Analyser.spam?(SpamWatcher::MailTracker, args[:model].account, args)
    end

    def self.spammer?(args)
      (args[:model].account.created_at > 14.days.ago) && args[:model].account.subscription_from_cache.trial? && !BaseRedis::SpamWatcher.sismember?(Redis::RedisKeys::SPAM_WHITELISTED_ACCOUNTS, args[:model].account.id) &&
      SpamWatcher::Analyser.spam?(SpamWatcher::MailTracker, args[:model].account, args)
    end

    def self.sending_attachments_as_such(template,ticket,comment = nil)
      if(template.last.match('{{include_attachments}}'))
        if comment
          attachments =  comment.attachments
        else
          attachments =  ticket.attachment_list({ attachments: true, item_attachments: true })
        end
      end
      attachments
    end

    def self.set_subject_and_content(user, ticket, note, e_notification, headers, template_metadata = {})
      subject, content = e_notification.get_requester_template(user)
      headers[:subject] = CGI.unescapeHTML(Liquid::Template.parse(subject).render({ "ticket" => ticket, "comment" => note, "approval" => ticket.get_final_approval }, **(template_metadata || {})))
      content
    end

    def build_references(ticket, headers)
      in_reply = in_reply_to(ticket)
      references = generate_email_references(ticket)
      headers["In-Reply-To"] = in_reply if in_reply.present?
      headers["References"] = references if references.present?
    end

    def include_attachments(attach)
      attach.each do |a|
        attachments[a.content_file_name] = {
            mime_type: a.content_content_type,
            content: Paperclip.io_adapters.for(a.content).read
        }
      end
  end
end
