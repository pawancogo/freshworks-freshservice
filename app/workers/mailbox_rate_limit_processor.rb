# frozen_string_literal: true
class MailboxRateLimitProcessor < BaseWorker
  sidekiq_options queue: :mailbox_rate_limit_event_processor

  def perform(args)
    account = Account.current
    begin
      Rails.logger.tagged('MAILBOX_RATE_LIMIT_EVENT') { Rails.logger.info(args) }
      default_mailboxes = get_default_mailboxes(account)
      return if default_mailboxes.blank?
      trigger_rate_limit_email(account, get_agent_emails_with_mailbox_privilege(account, default_mailboxes))
      mark_event_as_processed(account.id, args[:event])
    rescue => e
      Rails.logger.info "Exception occurred while processing the rate limit event account_id: #{account.id}, msg: #{e.message}, exp: #{e}"
    end
  end

  private

  def get_default_mailboxes(account)
    account.email_configs.where.not(id: account.smtp_mailboxes.pluck(:email_config_id))
  end

  def get_agent_emails_with_mailbox_privilege(account, default_mailboxes)
    user_roles_condition = { user_roles: {role_id: account.get_role_ids(:manage_email_settings)} }
    workspace_ids = default_mailboxes.pluck(:workspace_id).uniq.compact
    workspace_ids.push(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) if (workspace_ids - account.restricted_workspace_ids_from_cache).present?
    user_roles_condition[:user_roles].merge!({workspace_id: workspace_ids})
    account.get_admin_users(user_roles_condition).where(active: true, blocked: false).pluck(:email)
  end

  def trigger_rate_limit_email(account, admin_user_emails)
    EmailHelper.batch_emails(admin_user_emails) do |batch_recepients|
      MailboxRateLimitNotifier.send_mail({to_emails: batch_recepients, account_name: account.name}).deliver_custom
    end
    Rails.logger.info "Account #{account.id} has reached its hourly rate limit and a notification has been sent."
  end

  def mark_event_as_processed(account_id, event)
    key = Redis::RedisKeys::EMAIL_FUP_RATE_LIMIT_NOTIFICATION % { account_id: account_id, event: event }
    BaseRedis.set_key_and_expiry(key, true, 1.hour.to_i)
  end
end
