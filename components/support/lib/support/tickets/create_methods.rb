# frozen_string_literal: true
module Support::Tickets::CreateMethods
  include ::Helpdesk::Permission::Ticket
  include Ticket::TicketActions
  include ::PortalSelector::ControllerMethods

  private

  def allowed_to_create_ticket?
    current_user.try(:agent?) || can_create_ticket?(params.dig(:helpdesk_ticket, :email))
  end

  def can_user_access_portal?(portal)
    current_user.accessible_portal?(portal)
  end

  # rubocop:disable Style/GuardClause
  # rubocop:disable Metrics/AbcSize
  def create_ticket(need_captcha: nil)
    whitelist_ticket_params
    drop_invalid_cc_emails
    @ticket = current_account.tickets.build(get_ticket_params(fetch_valid_emails params[:cc_emails]))
    return if need_captcha && recaptcha_invalid?
    return unless validate_cc_emails(cc_emails, @ticket)
    set_default_values
    associate_attachments(@ticket, params)
    build_ticket_attachments
    validate_business_rules(:requester, :new_form, params, :helpdesk_ticket, @ticket, false, nil, {render: false})
    validate_ticket(@ticket) if Account.current.ticket_custom_lookup?
    if @ticket.errors.empty? && @ticket.save_ticket
      notify_cc_people(cc_emails) if cc_emails.any?
      true
    end
  end
  # rubocop:enable Style/GuardClause
  # rubocop:enable Metrics/AbcSize

  def recaptcha_invalid?
    !(current_user || verify_recaptcha(model: @ticket,
                                       message: I18n.t('captcha_verify_message'),
                                       hostname: current_portal.method(:matches_host?),
                                       secret_key: current_account.recaptcha_secret_key))
  end

  def drop_invalid_cc_emails
    return unless  params[:cc_emails]
    params[:cc_emails], dropped_cc_emails = fetch_permissible_cc(current_user, params[:cc_emails], current_account)
    params[:dropped_cc_emails] = dropped_cc_emails.join(',')
  end

  def cc_emails
    @cc_emails ||= @ticket[:cc_email][:cc_emails]
  end

  def validate_ticket(ticket)
    return if params[:helpdesk_ticket][:custom_field].blank?
    ticket_validation = SupportTicketValidation.new(ticket, params[:helpdesk_ticket])
    ticket_validation.valid?
  end
end
