# frozen_string_literal: true
module CustomMailbox
  extend ActiveSupport::Concern
  include MailboxConstants

  PRIVATE_KEY = OpenSSL::PKey::RSA.new(File.read('config/cert/private.pem'), 'freshserviceprivate')

  included do

    self.primary_key = :id

    belongs_to :email_config
    belongs_to_account

    before_create :check_feature
    before_save :encrypt_password, unless: :oauth?

    after_commit :check_error_and_send_mail, on: :update
    after_commit :clear_cache, on: [:update, :destroy], if: -> { destroyed? || previous_changes.key?(:error_type) }

    scope :errors, -> { where('error_type > ?', RUNNING) }
  end

  def decrypt_password
    oauth? ? password : PRIVATE_KEY.private_decrypt(Base64.decode64(password))
  end

  def created?
    transaction_include_any_action?([:create])
  end

  def error_state?
    error_type.to_i > RUNNING
  end

  def process_and_update_error_type(error_code)
    if error_type == error_code
      Rails.logger.info('custom mailbox status : Same error type as before')
      return
    end
    update_attribute(:error_type, error_code)
  end

  def oauth?
    authentication.match?(/oauth/)
  end

  def send_warning_notification_mail(message)
    EmailConfigNotifier.send_with_sidekiq(:custom_mailbox_error, { to_emails: get_to_emails, email_mailbox: get_mailbox_address, failure_count: message[:failure_count], warning_notification: true })
  end

  private

  def check_feature
    return if account.features_included?(:mailbox)
    raise BadRequestException.new(fallback_location: Rails.application.routes.url_helpers.admin_email_configs_path)
  end

  def encrypt_password
    self.password = HashUtil.encrypt_password(password) if password_changed? and password.present?
  end

  def clear_cache
    key = MemcacheKeys.key(:custom_mailbox_error_status, account_id)
    MemcacheKeys.delete_from_cache(key)
    return unless Workspace.multi_workspace_mode?
    key = MemcacheKeys.key(:ws_custom_mailbox_error_status, account_id)
    MemcacheKeys.delete_from_cache(key)
  end

  def check_error_and_send_mail
    return if error_type.to_i.in?(MailboxConstants::EXCLUDE_NOTIFICATION_TYPES)
    EmailConfigNotifier.send_with_sidekiq(:custom_mailbox_error, { to_emails: get_to_emails, email_mailbox: get_mailbox_address, error_type_name: error_type_name, is_imap: is_a?(ImapMailbox) })
  end

  def get_mailbox_address
    return user_name unless Account.current.custom_mailbox_enhancements?
    email_config.name.present? ? "<b>#{email_config.name}</b>(#{email_config.reply_email})" : email_config.reply_email
  end

  def get_to_emails
    if Account.current.custom_mailbox_enhancements? && Workspace.multi_workspace_mode?
      workspace_ids = [email_config.workspace_id]
      workspace_ids << Workspace::GLOBAL_WORKSPACE_DISPLAY_ID unless email_config.workspace.restricted?
      user_roles_condition = { user_roles: {role_id: account.get_role_ids(:manage_email_settings), workspace_id: workspace_ids} }
      account.get_admin_users(user_roles_condition).pluck(:email).uniq
    else
      account.account_managers.map(&:email)
    end
  end
end
