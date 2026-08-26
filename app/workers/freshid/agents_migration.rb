class Freshid::AgentsMigration < BaseWorker
  include Freshid::SnsErrorNotificationExtensions

  sidekiq_options :queue => :freshid_agents_migration, :retry => 0, :backtrace => true, :failures => :exhausted

  AGENTS_MIGRATION_WORKER_ERROR = "AGENTS_MIGRATION_WORKER_ERROR"
  FRESHID_MIGRATE_AGENTS_ERROR = "FRESHID_MIGRATE_AGENTS_ERROR"
  FRESHID_REVERT_AGENTS_ERROR = "FRESHID_REVERT_AGENTS_ERROR"
  FRESHID_USER_CREATION_ERROR = "FRESHID_USER_CREATION_ERROR"
  FRESHID_AGENT_PASSWORD_POLICY_ERROR = "FRESHID_AGENT_PASSWORD_POLICY_ERROR"
  FRESHID_PWD_RESET_EMAIL_NOTIF_ERROR = "FRESHID_PWD_RESET_EMAIL_NOTIF_ERROR"
  FRESHID_AGENT_INVITE_EMAIL_NOTIF_ERROR = "FRESHID_AGENT_INVITE_EMAIL_NOTIF_ERROR"

  def perform(args={})
    args.symbolize_keys!
    @revert_migration = args[:revert_migration] || false
    @account = Account.current
    @sandbox_sync = args[:sandbox_sync]
    @new_user_ids = args[:user_ids]
    return if @account.freshid_migration_in_progress?

    BaseRedis.set_key(Redis::RedisKeys.key(:freshid_migration, @account.id),(@revert_migration ? "Disabling" : "Enabling") + " freshid at #{Time.now.utc.to_i}")
    @revert_migration ? revert_freshid : migrate_agents

  rescue Exception => e
    log_migration_error(AGENTS_MIGRATION_WORKER_ERROR, { revert_migration: @revert_migration }, e)
  ensure
    BaseRedis.remove_key(Redis::RedisKeys.key(:freshid_migration, @account.id))
  end

  private
    def migrate_agents
      @account.set_freshid_key(true)
      if @sandbox_sync.nil?
        raise(ActiveRecord::Rollback, "FRESHID account not created") unless Freshid::Account.create({ name: @account.name, domain: @account.full_domain }).present?
        perform_migration_changes unless Thread.current[:sandbox_data_migration] || Thread.current[:account_clone]
        @account.technicians.find_each { |user| migrate_user_to_freshid(user) if user.freshid_authorization.blank? }
      elsif @sandbox_sync && @new_user_ids.present?
        @account.technicians.where(id: @new_user_ids).each { |user| migrate_user_to_freshid(user) if user.freshid_authorization.blank? }
      end
    rescue Exception => e
      log_migration_error(FRESHID_MIGRATE_AGENTS_ERROR, {}, e)
      @account.set_freshid_key(false)
    end

    def revert_freshid
      @account.set_freshid_key(false)
      perform_migration_changes if !(Thread.current[:sandbox_data_migration] || Thread.current[:account_clone])
      Freshid::Account.new({domain: @account.full_domain}).destroy
      @account.authorizations.where(provider: Freshid::Constants::FRESHID_PROVIDER).find_each do |auth| 
        auth.user.try(:clear_password_field)
        auth.destroy
      end
    rescue Exception => e
      log_migration_error(FRESHID_REVERT_AGENTS_ERROR, {}, e)
      @account.set_freshid_key(true)
    end

    def perform_migration_changes
      modify_agent_password_policy
      modify_password_reset_email_notification
      modify_agent_invitation_email_notification
    end

    def modify_agent_password_policy
      @revert_migration ? @account.build_default_password_policy(PasswordPolicy::USER_TYPE[:agent]).save! : @account.agent_password_policy.try(:destroy)
    rescue Exception => e
      log_migration_error(FRESHID_AGENT_PASSWORD_POLICY_ERROR, { revert_migration: @revert_migration }, e)
    end

    def modify_password_reset_email_notification
      password_reset_email_notification = @account.email_notifications.find_by(notification_type: EmailNotification::PASSWORD_RESET)
      password_reset_email_notification.update_attribute(:agent_notification, @revert_migration) if password_reset_email_notification.present?
    rescue Exception => e
      log_migration_error(FRESHID_PWD_RESET_EMAIL_NOTIF_ERROR, { revert_migration: @revert_migration }, e)
    end

    def modify_agent_invitation_email_notification
      agent_invitation_email_notification = @account.email_notifications.find_by(notification_type: EmailNotification::USER_INVITATION_FRESHID)
      return if (@revert_migration && agent_invitation_email_notification.blank?) || (!@revert_migration && agent_invitation_email_notification.present?)
      if @revert_migration || @account.is_sandbox?
        agent_invitation_email_notification.destroy
      else
        @account.email_notifications.create(
          notification_type: EmailNotification::USER_INVITATION_FRESHID, 
          requester_notification: false, 
          agent_notification: true, 
          agent_template: Itil::EmailNotificationConstants::AGENT_INVITE_NOTIFICATION[:agent_template], 
          agent_subject_template: Itil::EmailNotificationConstants::AGENT_INVITE_NOTIFICATION[:agent_subject_template]
        )
      end
    rescue Exception => e
      log_migration_error(FRESHID_AGENT_INVITE_EMAIL_NOTIF_ERROR, { revert_migration: @revert_migration }, e)
    end

    def migrate_user_to_freshid user
      user.create_freshid_user
      user.freshid = true
      user.save!
      user.enqueue_activation_email unless Thread.current[:sandbox_data_migration] || Thread.current[:account_clone]
    rescue Exception => e
      log_migration_error(FRESHID_USER_CREATION_ERROR, { u: user.id, email: user.email }, e)
    end

    def log_migration_error message, args, exception
      args.merge!({a: @account.try(:id), d: @account.try(:full_domain)})
      error_message = "#{message} :: "
      args.each { |key, value| error_message += "#{key}=#{value}, "}
      error_message += "e=#{exception.inspect}, backtrace=#{exception.backtrace}"
      Rails.logger.error error_message
      notify_error(message, args, exception)
    end
end