# frozen_string_literal: true
module Sandbox::Helper::EmailHelper

   SB_CREATE_EMAIL = "create"
   SB_CREATE_SSO_EMAIL = "create sso enabled"
   SB_SYNC_EMAIL = "sync"
   SB_DESTROY_EMAIL = "destroy"
   SB_CREATE_ERROR_EMAIL = "Create Error"
   SB_SYNC_VALIDATION_ERROR_EMAIL = "Sync Validation Error"
   SB_SYNC_ERROR_EMAIL = "Sync Error"
   SB_DESTROY_ERROR_EMAIL = "Destroy Error"
   ACCOUNT_CLONE = "Account Clone"
   CLONE_FAILURE = "CLONE_FAILURE"
   CLONE_DUP_DOMAIN = "CLONE_DUP_DOMAIN"
   SB_DIFF_ERROR_EMAIL = "Sandbox Diff Error"
   SB_EXPIRY_EMAIL = "Expiry Notification"

    def send_error_notification(error, process,prod_account_id,sandbox_account_id=nil)
      domain = Account.current.full_domain if Account.current.present?
      topic = SNS["sandbox_notification_topic"]
      subject = "Error while #{process} for production account #{prod_account_id}"
      message = "Sandbox :\n#{process} failure \nProduction account id: #{prod_account_id},\nSandbox account id: #{sandbox_account_id}\nPOD: #{PodConfig['CURRENT_POD']}
       \n Domain: #{domain}\n\n#{error}}"
      DevNotification.publish(topic, subject, message)
    end

    def send_notification(mail_type, subject, account, recipient, **options)
      return if Rails.env.test?
      Rails.logger.info("Sandbox notification #{subject} initiated to recipient- #{recipient}")
      sender = Freshservice::Support.email
      account_link = nil
      days_before_expiry = nil
      if mail_type.eql?(SB_CREATE_EMAIL)
        prod_account_id = account.prod_account_id
        account_link = account.host
        user = account.users.find_by(email: recipient).make_current
        user.perishable_token = Authlogic::Random.friendly_token
        user.save!
        Sharding.select_shard_of(prod_account_id) do
          prod_account = Account.fetch_by_id(prod_account_id).make_current
          if prod_account.main_portal.sso_enabled?
            account_link = Rails.application.routes.url_helpers.edit_password_reset_url(user.perishable_token, :host => account_link, :protocol=> account.url_protocol)
            mail_type = SB_CREATE_SSO_EMAIL
          end

          days_before_expiry = try_get_days_before_expiry(prod_account, options[:workspace_id])
        end

        account.make_current
        days_before_expiry ||= try_get_days_before_expiry(account, options[:workspace_id])
      end

      account_link ||= account.full_domain
      days_before_expiry ||= 0
      SandboxNotifier.send_with_sidekiq(:send_mail, {subject: subject, link: account_link, to_email: recipient,
        from_email: sender, type: mail_type, days_before_expiry: days_before_expiry})
    end

    def try_get_days_before_expiry(account, workspace_id)
      days_before_expiry = nil

      if workspace_id.present?
        sb_config = ::Config.find_by(account_id: account.id, config_type: ::Config::TYPES[:sandbox_config])
        expiry_date = sb_config&.config&.dig(:sandbox, :workspace_info, workspace_id, :expiry_date) ||
          sb_config&.config&.dig(:prod, :workspace_info, workspace_id, :expiry_date)
        days_before_expiry = (DateTime.parse(expiry_date.to_s) - DateTime.now).to_i if expiry_date.present?
      end

      if days_before_expiry.blank?
        latest_expiry_date = account.get_esm_final_expiry_date(context_tags: ['SandboxCreationEmail'])
        days_before_expiry = (latest_expiry_date - DateTime.now).to_i if latest_expiry_date.present?
      end

      days_before_expiry
    end

     def raise_ticket(mail_type, subject, account, sender)
      return # disabling sandbox error ticket creation for now, discussing with support team for a better way to handle this.
      Rails.logger.info("Sandbox error ticket initiated with #{subject} sender - #{sender}")
      SandboxNotifier.send_with_sidekiq(:send_mail, { subject: subject, link: account.full_domain, to_email: Freshservice::Support.email, from_email: sender, type: mail_type, account_id: account.id, pod: PodConfig['CURRENT_POD']})
    end
end
