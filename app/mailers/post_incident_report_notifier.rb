# frozen_string_literal: true
class PostIncidentReportNotifier < ApplicationMailer
  layout 'email_font'
  include EmailHelper
  include Helpdesk::NotifierFormattingMethods
  include Helpdesk::TicketNotifierHelper
  include Helpdesk::PrivateInlineAttachments
  include Helpdesk::Utils::LocaleMethods
  extend Helpdesk::Utils::LocaleMethods

  # To notify freddy / system created PIR's via email
  def freddy_generated_pir(args, ticket)
    headers = {
      to: args[:to],
      from: args[:from],
      subject: args[:subject],
      sent_on: Time.zone.now,
      'Reply-to' => '',
      'Auto-Submitted' => 'auto-generated',
      'X-Auto-Response-Suppress' => 'DR, RN, OOF, AutoReply'
    }
    headers.merge!(make_header('Freddy Generated PIR Notification', Account.current.id))
    ticket_mail_config = ticket.reply_email_config
    headers['X-SEND-VIA-CUSTOM-SMTP'] = ticket_mail_config.id if ticket_mail_config && ticket_mail_config.smtp_mailbox
    mail(headers) do |part|
      part.html do
        @body = args[:content]
        render 'email', formats: [:html]
      end
    end
  end

  # Send email notification to users when PIR is shared with them
  def self.send_pir_share_email(options)
    pir, user_performed, e_notification, users = PostIncidentReportNotifier.validate_pir_share_params(options)

    return nil unless validate_and_log_pir_share_params(pir, user_performed, e_notification, users, options)

    Rails.logger.info("PIR Share Email: Sending to #{users.size} user(s) for PIR ID: #{pir.id}")
    ActionMailer::Base.set_email_config pir.ticket.reply_email_config
    notifier = new(pir: pir, user_performed: user_performed, e_notification: e_notification, email_content: options[:email_content])
    notifier.notify_pir_sharers_by_email(users)
    Rails.logger.info("PIR Share Email: Successfully sent for PIR ID: #{pir.id}")
    nil # Return nil to prevent Sidekiq retry
  rescue => e
    Rails.logger.error("PIR Share Email Error: #{e.message}\n#{e.backtrace.join("\n")}")
    # Return nil instead of raising to prevent Sidekiq retry
    nil
  ensure
    I18n.locale = I18n.default_locale
  end

  def initialize(pir: nil, user_performed: nil, e_notification: nil, email_content: nil)
    super()
    @pir = pir
    @user_performed = user_performed
    @e_notification = e_notification
    @email_content = email_content
  end

  def self.validate_and_log_pir_share_params(pir, user_performed, e_notification, users, options)
    if pir.blank?
      Rails.logger.info("PIR Share Email: Skipping - PIR not found (ID: #{options[:pir_id]})")
      return false
    end

    if user_performed.blank?
      Rails.logger.info("PIR Share Email: Skipping - User not found (ID: #{options[:user_id]})")
      return false
    end

    if e_notification.blank?
      Rails.logger.info("PIR Share Email: Skipping - Email notification not found for PIR ID: #{pir.id}")
      return false
    end

    if users.empty?
      Rails.logger.info("PIR Share Email: Skipping - No users to notify (PIR ID: #{pir.id})")
      return false
    end

    unless e_notification.requester_notification?
      Rails.logger.info("PIR Share Email: Skipping - Requester notification disabled (PIR ID: #{pir.id})")
      return false
    end

    true
  end

  def self.validate_pir_share_params(options)
    pir = Account.current.post_incident_reports.find_by(id: options[:pir_id])
    return [nil, nil, nil, []] if pir.blank?

    pir.workspace.make_current
    e_notification = pir.workspace.email_notifications&.find_by(notification_type: Itil::EmailNotificationConstants::PIR_SHARED)
    user_performed = Account.current.all_users.where(deleted: false).find_by(id: options[:user_id])
    users = Account.current.users.where(id: options[:shared_user_ids])

    [pir, user_performed, e_notification, users]
  end

  def notify_pir_sharers_by_email(shared_users)
    all_sharers_emails = shared_users.map(&:email)
    shared_users.group_by(&:language).each do |_language, sharers|
      EmailHelper.batch_emails(sharers.map(&:email)) do |batch_recepients|
        deliver_pir_requester_notification(sharers.first, batch_recepients, all_sharers_emails)
      end
    end
  end

  # Multi-portal ITSM — bulk sharer path dedicated to:
  #   * PIR_SHARED — "Post-Incident Report shared"
  # Recipient-agnostic send via notify_pir_sharers_by_email; applies Option 1
  # requester-logic portal resolution using the underlying @pir.ticket.
  def deliver_pir_requester_notification(requester, receipes, to_emails)
    set_user_locale(requester)
    templates = parse_pir_templates(requester)
    render_hash = build_pir_render_hash
    mobile_url_hash = MobileFooterUrlEmailNotifications.construct_mobile_url(render_hash, @e_notification.notification_type, false, recipient: requester)
    template_metadata = resolve_pir_template_metadata
    email_versions = render_pir_email_versions(templates, mobile_url_hash, template_metadata)
    params = build_pir_email_params(to_emails, receipes, email_versions)

    Helpdesk::TicketNotifier.email_notification(params).deliver_custom
  ensure
    I18n.locale = I18n.default_locale
  end

  def parse_pir_templates(requester)
    requester_template = @e_notification.get_requester_template(requester)
    default_template_body = requester_template.last

    # Use custom email content if provided and different from default
    # Sanitize custom email content before parsing to prevent XSS
    template_body = if @email_content.present? && !normalized_html_equal?(@email_content, default_template_body)
      Helpdesk::HtmlSanitizer.clean(@email_content)
    else
      default_template_body
    end

    requester_plain_template = @e_notification.get_requester_plain_template(requester)
    {
      html: Liquid::TemplateWrapper.parse(template_body),
      plain: Liquid::TemplateWrapper.parse(requester_plain_template),
      subject: Liquid::TemplateWrapper.parse(requester_template.first)
    }
  end

  # Normalizes HTML content for comparison by removing insignificant whitespace
  # This handles HTML formatting differences like spaces between tags, newlines, etc.
  def normalized_html_equal?(content1, content2)
    normalize_html_for_comparison(content1) == normalize_html_for_comparison(content2)
  end

  def normalize_html_for_comparison(html)
    return '' if html.blank?
    html.to_s
        .gsub(/\s+/, ' ')           # Replace all whitespace sequences with single space
        .gsub(/>\s+</, '><')        # Remove spaces between HTML tags
        .gsub(/&nbsp;/i, ' ')      # Replace HTML non-breaking spaces with regular spaces
        .strip                      # Remove leading and trailing whitespace
  end

  private

  attr_reader :pir, :user_performed, :e_notification, :email_content

  def build_pir_render_hash
    render_hash = {
      'ticket' => @pir.ticket,
      'postincidentreport' => @pir.to_liquid,
      'service_desk_name_source' => { entity: @pir.ticket }
    }

    if @user_performed.present?
      render_hash['sharer_name'] = @user_performed.system_user? ? I18n.t('mailer_notifier.user_notifications.automation_rule') : @user_performed.name
    end
    render_hash
  end

  def render_pir_email_versions(templates, mobile_url_hash, template_metadata = {})
    template_metadata ||= {}
    # Sanitize rendered HTML before marking as safe to prevent XSS attacks
    rendered_html = templates[:html].render(mobile_url_hash, **template_metadata)
    rendered_plain = templates[:plain].render(mobile_url_hash, **template_metadata)
    # rubocop:disable Cop/CopDisableFinder, Rails/OutputSafety
    html_version = Helpdesk::HtmlSanitizer.clean(rendered_html).html_safe
    plain_version = Helpdesk::HtmlSanitizer.plain(rendered_plain).html_safe
    # rubocop:enable Cop/CopDisableFinder, Rails/OutputSafety
    subject = CGI.unescapeHTML(templates[:subject].render(mobile_url_hash, **template_metadata))
    { html: html_version, plain: plain_version, subject: subject }
  end

  def resolve_pir_template_metadata
    return {} unless Account.current&.multiple_portals_itsm_enabled?
    return {} if @pir.blank? || @pir.ticket.blank?

    WorkspaceStrategies::Helpers::PlaceholderMethods.fetch(
      'resolve_template_metadata',
      nil,
      resolution_type: :requester,
      requester: @pir.ticket.requester,
      workspace: @pir.ticket.workspace,
      source_portal: @pir.ticket.try(:source_portal),
      entity: @pir.ticket
    )
  end

  def build_pir_email_params(to_emails, receipes, email_versions)
    params = {
      ticket: @pir.ticket,
      notification_type: @e_notification.notification_type,
      receips: to_emails,
      email_body_plain: email_versions[:plain],
      email_body_html: email_versions[:html],
      subject: email_versions[:subject],
      smtp_envelope_to: receipes
    }
    params[:email_type] = EmailHelper::SYSTEM if @user_performed.present? && @user_performed.system_user?
    params
  end
end
