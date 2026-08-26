module ActionMailerCallbacks
  CATEGORIES = [
    [:default, 1],
    [:new,     2],
    [:spam,    3]
  ].freeze

  CATEGORY_BY_TYPE = Hash[CATEGORIES].freeze

  CUSTOM_HEADERS = %w[X-FD-Type X-FD-Account-Id X-FD-Ticket-Id X-FD-Note-Id X-SOURCE X-EMAIL-TYPE X-EMAIL-CONTEXT].deep_freeze
  DEFAULT_HEADER_VALUE = -1

  def set_email_config(_email_config)
    Thread.current[:email_config] = _email_config
  end

  def unset_email_config
    Thread.current[:email_config] = nil
  end

  def set_smtp_settings(mail)
    mail_headers = get_custom_header_values(mail)
    mail = mail_headers["mail"]
    mail_type = mail_headers["X-FD-Type"]
    account_id = mail_headers["X-FD-Account-Id"]
    ticket_id = mail_headers["X-FD-Ticket-Id"]
    note_id = mail_headers["X-FD-Note-Id"]
    email_context = mail_headers["X-EMAIL-CONTEXT"]
    if email_config && email_config.smtp_mailbox
      reset_smtp_settings(mail)
      mail.header["X-SEND-VIA-CUSTOM-SMTP"] = email_config.id
      set_custom_headers(mail, account_id, ticket_id, mail_type, note_id, email_context)
    elsif email_config && email_config.category
      category_id = email_config.category
      self.smtp_settings = read_smtp_settings(category_id)
      mail.delivery_method(:smtp, read_smtp_settings(category_id))
      set_custom_headers(mail, account_id, ticket_id, mail_type, note_id, email_context)
    else
      reset_smtp_settings(mail)
      set_custom_headers(mail, account_id, ticket_id, mail_type, note_id, email_context)
    end
    mail.header["X-ACCOUNT-ID"] = account_id
    mail.header["X-SOURCE"] = mail_headers["X-SOURCE"]
    mail.header["X-EMAIL-CLASSIFICATION"] = mail_type
    if mail_headers["X-EMAIL-TYPE"].eql?(EmailHelper::INTERNAL)
      # when email type comes in as INTERNAL, X-ACCOUNT-TYPE needs to be set to monitoring. Email service sets monitoring emails
      # with high priority IPs for definite delivery. X-EMAIL-TYPE can be set as anything, doesnt matter.
      mail.header["X-ACCOUNT-TYPE"] = EmailHelper::MONITORING
      mail.header["X-EMAIL-TYPE"] = EmailHelper::NOTIFICATION
    else
      mail.header["X-ACCOUNT-TYPE"] = Account.current.subscription_from_cache.state.upcase rescue EmailHelper::MONITORING
      mail.header["X-ACCOUNT-CREATED-AT"] = Account.current.created_at rescue ''
      mail.header["X-ACCOUNT-MRR"] = Account.current.subscription_from_cache.cmrr rescue 0
      mail.header["X-ORG-ID"] = Account.current.organisation.try(:org_uid) if Account.current&.organisation.present?
      # This is supposed to be set by email notification as part of make_header call so that we can access the user ID and set it here.
      # mail.header["X-USER-ID" = ''
      mail.header["X-EMAIL-TYPE"] = mail_headers["X-EMAIL-TYPE"]
    end
  end

  def reset_smtp_settings(mail)
    account = Account.current
    key = :default unless account
    key ||= (account.created_at > Time.zone.parse(2.months.ago.to_s)) ? :new : :default
    category_id = CATEGORY_BY_TYPE[key]
    Rails.logger.debug { "Fetched category : #{category_id} while email delivery#{%Q( for account : #{account.id}) if account}" }
    settings = read_smtp_settings(category_id)
    self.smtp_settings = settings
    mail.delivery_method(:smtp, settings)
    category_id
  end

  private

  def email_config
    Thread.current[:email_config]
  end

  def read_smtp_settings(category_id)
    account = Account.current
    category_id = CATEGORY_BY_TYPE[:spam] if(account && account.spam_blacklist_feature?)
    category = "category_#{category_id}".to_sym
    if !Helpdesk::EMAIL[category].nil?
      Helpdesk::EMAIL[category][Rails.env.to_sym]
    else
      Helpdesk::EMAIL[:outgoing][Rails.env.to_sym]
    end
  end

  def get_custom_header_values(mail)
    mail_headers = {}
    CUSTOM_HEADERS.each_with_index do |header_value, index|
      if(mail.header[header_value].present? && mail.header[header_value].value.present?)
        mail_headers[header_value] =  mail.header[header_value].value
        mail.header[header_value] = nil
      else
        mail_headers[header_value] = ((index == 0) ? "empty" : DEFAULT_HEADER_VALUE)
      end
    end
    mail_headers["mail"] = mail
    mail_headers
  end

  def set_custom_headers(mail, account_id, ticket_id, mail_type, note_id, email_context)
    mail.header['X-CUSTOM-PARAMS'] = "{\"unique_args\":{\"account_id\": #{account_id},\"ticket_id\":#{ticket_id},\"note_id\": #{note_id},\"email_type\":\"#{mail_type}\",\"email_context\":\"#{email_context}\"}}"
  end
end

ActionMailer::Base.send(:extend, ActionMailerCallbacks)

require 'auto_link_mail_interceptor'
require 'mail_log_subscriber'
require 'mail_observer'
ActionMailer::Base.register_interceptor(AutoLinkMailInterceptor)
ActionMailer::Base.register_observer(MailObserver)
