class  Helpdesk::WatcherNotifier < ApplicationMailer

  layout "email_font"

  include EmailHelper
  include Helpdesk::Utils::LocaleMethods
  include Helpdesk::PrivateInlineAttachments

  # rubocop:disable Cop/CopDisableFinder, Rails/OutputSafety, Rails/TimeZone
  def notify_new_watcher(ticket, subscription, agent_name, email_type = NOTIFICATION)
    with_liquid_escape(ticket) do
      ActionMailer::Base.set_email_config ticket.reply_email_config

      account = (Account.current || ticket.account)
      agent = subscription.user
      e_notification = ticket.workspace.email_notifications.find_by(notification_type: Itil::EmailNotification::ADDED_AS_WATCHER)
      return unless e_notification.agent_notification?
      agent_template = e_notification.get_agent_template(agent)
      agent_plain_template = e_notification.get_agent_plain_template(agent)
      a_template = Liquid::TemplateWrapper.parse(agent_template.last)
      a_plain_template = Liquid::TemplateWrapper.parse(agent_plain_template.gsub("{{ticket.description}}", "{{ticket.description_text}}"))
      a_s_template = Liquid::TemplateWrapper.parse(agent_template.first)
      service_desk_name_data = { entity: ticket, recipient: agent }
      template_metadata = WorkspaceStrategies::Helpers::PlaceholderMethods.fetch('resolve_template_metadata', agent)

      resolved_portal = Email::PortalResolver.resolve(resolution_type: :workspace, workspace: ticket.workspace)
      resolved_host = resolved_portal&.host || account.host
      resolved_protocol = resolved_portal&.url_protocol || ticket.url_protocol

      email_subject = RailsFullSanitizer.sanitize(a_s_template.render({'ticket' => ticket, 'service_desk_name_source' => service_desk_name_data,  'agent_name' => agent_name}, **template_metadata))

      headers = {
        :subject   => CGI.unescapeHTML(email_subject),
        :to        => agent.email,
        :from      => ticket.friendly_reply_email,
        :sent_on   => Time.now,
        "Reply-to" => "",
        "Auto-Submitted" => "auto-generated",
        "X-Auto-Response-Suppress" => "DR, RN, OOF, AutoReply"
      }
      email_type_text = get_notification_type_text(account, e_notification.notification_type, 'Notify New Watcher')
      headers.merge!(make_header(email_type_text, ticket.account_id, email_type, ticket.display_id, nil, ticket.source))

      options = { 'ticket' => ticket, 'service_desk_name_source' => service_desk_name_data, 'watcher_name' => agent.name, 'agent_name' => agent_name,
        'unsubscribe_url' => unsubscribe_helpdesk_ticket_subscriptions_url(ticket, host: resolved_host, protocol: resolved_protocol) }

      @body_html = a_template.render(options, **template_metadata).html_safe
      @body_html = update_text(@body_html) if Account.current.features_included?(:private_inline)
      @body = a_plain_template.render(options, **template_metadata).html_safe

      mail(headers) do |part|
        part.text { render "notify_watcher_addition_or_removal", formats: [:text] }
        part.html { render "notify_watcher_addition_or_removal", formats: [:html] }
      end
    end
  end
  # rubocop:enable Cop/CopDisableFinder, Rails/OutputSafety, Rails/TimeZone

  def notify_on_reply(ticket, subscription, note)
    begin
      set_current_user(subscription.user)
      set_locale
    ActionMailer::Base.set_email_config ticket.reply_email_config

    headers = {
      :subject => CGI.unescapeHTML(ticket_monitor_subject(ticket)),
      :to      => subscription.user.email,
      :from    => ticket.friendly_reply_email,
      :sent_on => Time.now,
      "Reply-to" => "",
      "Auto-Submitted" => "auto-generated",
      "X-Auto-Response-Suppress" => "DR, RN, OOF, AutoReply"
    }
    headers.merge!(make_header("Notify On Reply", ticket.account_id, NOTIFICATION, ticket.display_id, nil, ticket.source))
    @ticket = ticket
    @subscription = subscription 
    @note = note
    @account = ticket.account
    mail(headers) do |part|
      part.text { render "notify_on_reply", formats: [:text] }
      part.html { render "notify_on_reply", formats: [:html] }
    end
    ensure
      User.reset_current_user
      I18n.locale = I18n.default_locale
    end
  end

  def notify_on_status_change(ticket, subscription, status , agent_name)
    begin
      set_current_user(subscription.user)
      set_locale
    ActionMailer::Base.set_email_config ticket.reply_email_config

    headers = {
      :subject => CGI.unescapeHTML(ticket_monitor_subject(ticket)),
      :to      => subscription.user.email,
      :from    => ticket.friendly_reply_email,
      :sent_on => Time.zone.now,
      "Reply-to" => "",
      "Auto-Submitted" => "auto-generated",
      "X-Auto-Response-Suppress" => "DR, RN, OOF, AutoReply"
    }
    headers.merge!(make_header("Notify On Status Change", ticket.account_id, NOTIFICATION, ticket.display_id, nil, ticket.source))
    @ticket = ticket
    @subscription = subscription
    @status = status
    @agent_name = agent_name
    @account = ticket.account
    mail(headers) do |part|
      part.text { render "notify_on_status_change", formats: [:text] }
      part.html { render "notify_on_status_change", formats: [:html] }
    end
    ensure
      User.reset_current_user
      I18n.locale = I18n.default_locale
    end
  end

  # rubocop:disable Cop/CopDisableFinder, Rails/OutputSafety, Rails/TimeZone
  def notify_watcher_on_removal(ticket, user)
    with_liquid_escape(ticket) do
      ActionMailer::Base.set_email_config ticket.reply_email_config
      account = (Account.current || ticket.account)
      e_notification = ticket.workspace.email_notifications.find_by(notification_type: Itil::EmailNotification::REMOVED_AS_WATCHER)
      return unless e_notification.agent_notification?
      agent_template = e_notification.get_agent_template(user)
      agent_plain_template = e_notification.get_agent_plain_template(user)
      a_template = Liquid::TemplateWrapper.parse(agent_template.last)
      a_plain_template = Liquid::TemplateWrapper.parse(agent_plain_template.gsub("{{ticket.description}}", "{{ticket.description_text}}"))
      a_s_template = Liquid::TemplateWrapper.parse(agent_template.first)
      service_desk_name_data = { entity: ticket, recipient: user }
      template_metadata = WorkspaceStrategies::Helpers::PlaceholderMethods.fetch('resolve_template_metadata', user)
      email_subject = a_s_template.render({'ticket' => ticket, 'service_desk_name_source' => service_desk_name_data}, **template_metadata)
      headers = {
        :subject   => CGI.unescapeHTML(email_subject),
        :to        => user.email,
        :from      => ticket.friendly_reply_email,
        :sent_on   => Time.now,
        "Reply-to" => "",
        "Auto-Submitted" => "auto-generated",
        "X-Auto-Response-Suppress" => "DR, RN, OOF, AutoReply"
      }
      email_type_text = get_notification_type_text(account, e_notification.notification_type, 'Notify Removed Watcher')
      headers.merge!(make_header(email_type_text, ticket.account_id, NOTIFICATION, ticket.display_id, nil, ticket.source))

      options = { 'ticket' => ticket, 'service_desk_name_source' => service_desk_name_data, 'watcher_name' => user.name }

      @body_html = a_template.render(options, **template_metadata).html_safe
      @body_html = update_text(@body_html) if Account.current.features_included?(:private_inline)
      @body = a_plain_template.render(options, **template_metadata).html_safe
      mail(headers) do |part|
        part.text { render "notify_watcher_addition_or_removal", formats: [:text] }
        part.html { render "notify_watcher_addition_or_removal", formats: [:html] }
      end
    end
  end
  # rubocop:enable Cop/CopDisableFinder, Rails/OutputSafety, Rails/TimeZone

  private
    def ticket_monitor_subject(ticket)
      "New Activity #{ticket.encode_display_id} #{ticket.subject} "
    end

    def set_current_user(user)
      user.make_current
    end

    def with_liquid_escape(mod)
    begin
      return yield unless mod.is_a?(Helpdesk::Ticket)
      escape_liquid_attributes_prev_val = mod.escape_liquid_attributes
      mod.escape_liquid_attributes = true if Account.current&.itsm_ticket_subject_html_sanitize?
      yield
    ensure
      mod.escape_liquid_attributes = escape_liquid_attributes_prev_val if mod.is_a?(Helpdesk::Ticket)
    end
  end
end