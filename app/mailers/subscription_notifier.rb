class SubscriptionNotifier < ApplicationMailer
  include ActionView::Helpers::NumberHelper
  include EmailHelper

  layout "email_font"

  REMINDER_EMAIL_TYPE = %w(downgrade_request_reminder cancellation_request_reminder subscription_change_request_reminder)

  SUBSCRIPTION_EMAILS = {
    account_downgrade_scheduled: ['accounts.cancel.downgrade_request.email.subject'],
    account_cancellation_scheduled: ['accounts.cancel.cancel_request_modal.email.subject'],
    scheduled_downgrade_removed: ['accounts.cancel.scheduled_request_removed.email.subject', { request_type: 'Downgrade' }],
    scheduled_cancellation_removed: ['accounts.cancel.scheduled_request_removed.email.subject', { request_type: 'Cancellation'}],
    downgrade_request_reminder: ['accounts.cancel.downgrade_request.email.reminder_subject'],
    cancellation_request_reminder: ['accounts.cancel.cancel_request_modal.email.reminder_subject'],
    subscription_changes_scheduled: ['accounts.cancel.subscription_changes_scheduled.email.subject'],
    subscription_scheduled_changes_removed: ['accounts.cancel.subscription_scheduled_changes_removed.email.subject'],
    subscription_change_request_reminder: ['accounts.cancel.subscription_change_request_reminder.email.subject']
  }
  
  def sub_error(options={})
    account_id = -1
    account_id = Account.find_by(full_domain: options[:full_domain]).try(:id) if(options[:full_domain])
    setup_email("kiran@freshdesk.com", "Error in Subscription module for #{options[:custom_message]}", account_id, "Subscription Error")
    @message = options[:error_msg]
    @full_domain = options[:full_domain]
    mail(@headers) do |part|
      part.html { render "sub_error", :formats => [:html] }
    end
  end
  
  def welcome(account)
    setup_email(account.admin_email, "Welcome to #{Freshservice::Support.support_name}!", 'vijay@freshdesk.com', account.id, 'Welcome')
    @account = account
    @host = account.host
    @support_email = Freshservice::Support.email
    mail(@headers) do |part|
      part.html { render "welcome", :formats => [:html] }
    end
  end
  
  def trial_expiring(user, subscription, trial_days = nil)
    setup_email(user, "Your #{Freshservice::Support.support_name} trial expires in #{trial_days}", user.account_id, 'Trial Expiring')
    setup_bcc("kiran@freshdesk.com")
    @user = user
    @subscription = subscription
    @trial_days = trial_days

    mail(@headers) do |part|
      part.html { render "trial_expiring", :formats => [:html] }
    end
  end
  
  def charge_receipt(subscription_payment)
    setup_email(subscription_payment.subscription.invoice_emails, "Your #{Freshservice::Support.support_name} invoice", subscription_payment.account_id, 'Charge Receipt')
    setup_bcc
    @subscription = subscription_payment.subscription
    @amount = subscription_payment.amount
    @subscription_payment = subscription_payment 
    mail(@headers) do |part|
      part.html { render "charge_receipt", :formats => [:html]}
    end
  end
  
  def day_pass_receipt(quantity, subscription_payment)
    setup_email(subscription_payment.subscription.invoice_emails, "Your #{Freshservice::Support.support_name} invoice", subscription_payment.account_id, 'Day Pass Receipt')
    setup_bcc
    @units = quantity
    @subscription_payment = subscription_payment 
    @subscription = subscription_payment.subscription
    mail(@headers) do |part|
      part.html { render "day_pass_receipt", :formats => [:html]}
    end
  end
  
  def misc_receipt(subscription_payment,description)
    setup_email(subscription_payment.subscription.invoice_emails, "Your #{Freshservice::Support.support_name} invoice", subscription_payment.account_id, 'Misc Receipt')
    setup_bcc
    @subscription = subscription_payment.subscription
    @subscription_payment = subscription_payment
    @description = description
    mail(@headers) do |part|
      part.html { render "misc_receipt", :formats => [:html]}
    end
  end
  
  def charge_failure(subscription)
    setup_email(subscription.invoice_emails, "Your #{Freshservice::Support.support_name} renewal failed", subscription.account_id, 'Charge Failure')
    @bcc = Freshservice::Support.email
    @subscription = subscription
    mail(@headers) do |part|
      part.html { render "charge_failure", :formats => [:html]}
    end   
  end
  
  def account_deleted(account, feedback)
    setup_email(Freshservice::Support.email, "#{account.full_domain} is deleted", account.id, "Account Deleted")
    @account = account 
    @reason  = feedback
    mail(@headers) do |part|
      part.html { render "account_deleted", :formats => [:html]}
    end
  end

  def requested_for_upgrade_yir(account, user, options = {})
    setup_email(Freshservice::Support.email, "Freshservice-Upsell: 2019 New Year Video Campaign [#{account.full_domain}]", 'praveen.jammy@freshworks.com', account.id, "Account Upgrade Request YIR")
    @account = account
    @user = user
    @pod_info = PodConfig['CURRENT_POD']
    mail(@headers) do |part|
      part.html { render "upgrade_request_yir", formats: [:html]}
    end
  end

  def downgraded_to_sprout(account, feedback, plan_name, cmrr)
    setup_email(Freshservice::Support.email, "#{account.full_domain} has downgraded to sprout", account.id, "Downgraded to sprout")
    @account = account 
    @reason  = feedback
    @plan_name = plan_name
    @cmrr = cmrr
    mail(@headers) do |part|
      part.html { render "downgraded_to_sprout", :formats => [:html]}
    end
  end

  def get_feedback(account, user, feedback)
    setup_email(feedback[:feedback_send_email] || Freshservice::Support.email, feedback[:feedback_subject] + "Feedback from #{account.full_domain}", user.email, account.id, feedback[:feedback_mail_type])
    @user = user
    @account = account 
    @reason  = feedback[:feedback_msg]
    mail(@headers) do |part|
      part.html { render "feedback_template", :formats => [:html]}
    end
  end

  def send_asset_pricing_query(account, user)
    setup_email(Freshservice::Support.email, "FS ITAM pricing change query from #{account.name}(#{account.id})", user.email, account.id, 'Asset Pricing Query')
    @user = user
    @account = account
    mail(@headers) do |part|
      part.html { render 'asset_pricing_template', formats: [:html] }
    end
  end

  def admin_spam_watcher_blocked(account)
    @headers = {
      from: Freshservice::Support.email,
      to: account.admin_email,
      subject: "#{Freshservice::Support.support_name} :: Spam watcher",
      sent_on: Time.zone.now
    }
    @headers.merge!(make_header("Admin Spam Watcher Blocked", account.id))
    @account = account
    mail(@headers) do |part|
      part.html { render "admin_spam_watcher_blocked", :formats => [:html] }
    end
  end

  def subscription_downgraded(subscription, old_subscription)
    setup_email(Freshservice::Support.email, "#{subscription.account.full_domain} downgraded", subscription.account_id, "Subscription Downgraded")
    @subscription = subscription
    @old_subscription = old_subscription
    mail(@headers) do |part|
      part.html { render "subscription_downgraded", :formats => [:html]}
    end
  end

  def trial_subscription_notify(account, features = nil, is_support, action)
    @account = account
    @trial_subscription = account.trial_subscriptions.last
    @features = features
    @trial_plan = SubscriptionPlan.formatted_plan_display_name(@trial_subscription.trial_plan)
    if(is_support)
      to_email = AppConfig['try_higher_plan_email'][Rails.env]
      from_email = 'explore.plan@freshservice.com'
      reply_to = ' '
      subject = ExplorePlanHelper::TrialSubscription::SUPPORT_SUBJECT_TEMPLATE[action][:subject].call
      template = ExplorePlanHelper::TrialSubscription::SUPPORT_SUBJECT_TEMPLATE[action][:template]
    else
      to_email = Account.current.roles.account_admin_role.users.map(&:email).join(',')
      from_email = Freshservice::Support.email
      reply_to = from_email
      subject = ExplorePlanHelper::TrialSubscription::AGENT_SUBJECT_TEMPLATE[action][:subject].call(@trial_plan)
      template = ExplorePlanHelper::TrialSubscription::AGENT_SUBJECT_TEMPLATE[action][:template]
    end
    headers = {
      subject: subject,
      to: to_email,
      from: from_email,
      sent_on: Time.current,
      "Reply-to": reply_to,
      "Auto-Submitted": "auto-generated",
      "X-Auto-Response-Suppress": "DR, RN, OOF, AutoReply"
    }
    headers.merge!(make_header("Explore Plan", account.id))

    mail(headers) do |part|
      part.html { render template, formats: [:html] }
    end
  end

  def send_yammer_auth_failure(account)
    setup_email(account.notification_emails, "Re-Enable Your Yammer Integration with Freshservice", Freshservice::Support.email, account.id, "Yammer Auth Failure")
    @admin_name = account.admin_first_name
    @integration_url = "#{account.host}/integrations/applications"
    mail(@headers) do |part|
      part.html { render "send_yammer_auth_failure", :formats => [:html]}
    end
  end

  def acc_restriction_notify(account, user, to_state="restricted")
    to_email = ["pramod.babu@freshworks.com", "anbazhagan.mathiazhagan@freshworks.com"]#notifying to the marketing team ppl
    @headers = {
      from: Freshservice::Support.email,
      to: to_email,
      subject: "Account State Changed - #{account.full_domain}",
      sent_on: Time.zone.now
    }
    @headers.merge!(make_header("Account state changed", account.id))
    @user = user
    @account = account 
    @from_state = (to_state == "restricted") ? "active" : "restricted"
    @to_state = to_state
    mail(@headers) do |part|
      part.html { render "account_restricted", :formats => [:html]}
    end
  end

  def admin_account_cancelled(account, account_admins_email_list)
    setup_email(account_admins_email_list, t('accounts.cancel.email.subject', account_full_domain: account.full_domain),
                Freshservice::Support.email, account.id, t('accounts.cancel.email.header'))
    @account = account
    @paid_account_msg = account.paid?
    mail(@headers) do |part|
      part.html { render "admin_account_cancelled", formats: [:html] }
    end
  end

  [:cancellation, :downgrade].each do |elem| # cancel_request_reminder not available for API V1
    ["account_#{elem}_scheduled", "scheduled_#{elem}_removed", "#{elem}_request_reminder"].each do |method_name|
      define_method(method_name) do |account, config={}|
        return if account.skip_subscription_schedule_email?
        account_admins_email_list = account.account_managers.map(&:email).join(',')
        @account = account
        @config = config
        @paid_account_msg = account.paid?
        @support_email = Freshservice::Support.email
        render_email(account, method_name, { to_emails: account_admins_email_list, from_email: AppConfig['subscription_email'], header_text: 'accounts.cancel.email.header' })
      end
    end
  end

  # Above similar code will be cleaned up after UBX migration.
  [:subscription_changes_scheduled, :subscription_scheduled_changes_removed, :subscription_change_request_reminder].each do |method_name|
    define_method(method_name) do |account, config = {}|
      return if account.skip_subscription_schedule_email?
      to_emails = account.account_managers.map(&:email).join(',')
      @account = account
      @config = config
      render_email(account, method_name, { to_emails: to_emails, from_email: AppConfig['subscription_email'], header_text: t('accounts.cancel.subscription_changes')})
    end
  end

  def subscription_creation_failure(account_id, error_msg, params)
    to_emails = Rails.env.staging? ? %w[bharath.padmanaban@freshworks.com arvinthraaj.kathirvel@freshworks.com anil.kumar@freshworks.com] : PRICING_TEAM
    @error_msg = error_msg
    @account_id = account_id
    setup_email(to_emails, "#{Rails.env.capitalize} Subscription creation failure for account - #{account_id} [#{PodConfig['CURRENT_POD']}]", AppConfig['billing_email'], account_id, 'Subscription creation')
    mail(@headers) do |part|
      part.html { render "subscription_creation_failure", formats: [:html] }
      attachments["#{account_id}.txt"] = { mime_type: 'text/csv', content: params.to_h }
    end
  end

  def subscription_resync_failure(account, error_msg, params = {})
    @error_msg = error_msg
    @account = account
    setup_email(PRICING_TEAM, "#{Rails.env.capitalize} Subscription_Resync_Failure for account - #{@account.id} [#{PodConfig['CURRENT_POD']}]", AppConfig['billing_email'], @account.id, 'Subscription Resync failure')
    mail(@headers) do |part|
      part.html { render "subscription_resync_failure", formats: [:html] }
      attachments["#{account.id}.txt"] = { mime_type: 'text/csv', content: params.to_h }
    end
  end

  def invalid_essentials_plan_change(account, options = {})
    to_emails = Rails.env.production? ? BILLING_INCIDENTS : %w[bharath.padmanaban@freshworks.com arvinthraaj.kathirvel@freshworks.com pritha.mohan@freshworks.com]
    subject = if options.dig(:subscription_changes_scheduled)
      "Subscription change request for the Freshservice account #{account.full_domain} - #{account.id} has been deleted [#{current_pod}]"
    else
      "Invalid subscription change for the Freshservice account #{account.full_domain} - #{account.id} [#{current_pod}]"
    end
    setup_email(to_emails, subject, AppConfig['billing_email'], account.id, 'Subscription Error')
    @headers[:cc] = PRICING_TEAM if Rails.env.production?
    mail(@headers) do |part|
      part.html { render 'invalid_essentials_plan_change', locals: { account: account, options: options }, formats: [:html] }
    end
  end

  def demo_email(account, user)
    @headers = {
      from: user.email,
      to: Freshservice::Support.email,
      subject: "Freshservice Demo Requested for Account Id - #{account.id}",
      sent_on: Time.now
    }
    @user = user
    @account = account
    @time = Time.now
    mail(@headers) do |part|
      part.html { render "demo_email", formats: [:html]}
    end
  end

  def api_pack_addon_update(account, reason, quantity)
    @headers = {
      from: Helpdesk::EMAIL[:requester_from_address],
      to: Helpdesk::EMAIL[:fsdevopsemail],
      cc: "",
      subject: "API Pack changed for the account - #{account.id}",
      sent_on: Time.now
    }
    @account = account
    @reason = reason
    @quantity = quantity
    mail(@headers) do |part|
      part.html { render "api_pack_addon", formats: [:html] }
    end
  end

  def render_email(account, method_name, email_setup_hash)
    setup_email(email_setup_hash[:to_emails], nil, email_setup_hash[:from_email], account.id, email_setup_hash[:header_text])
    mail(@headers) do |part|
      part.html { render method_name, formats: [:html] }
    end
  end

  def default_i18n_subject(interpolations = {}) # :doc:
    subject, attributes = get_trans_subject
    subject = subject + '_msp' if subject && @account.subscription.core? && !REMINDER_EMAIL_TYPE.include?(action_name)
    return CustomTranslate.by_cloud_strategy(subject, **attributes) if @account.esm_cloud_type?

    I18n.t(subject, **attributes) if subject.present?
  end

  def get_trans_subject
    email_subject_hash = SUBSCRIPTION_EMAILS[action_name.to_sym]
    next_update_at = (action_name == 'account_cancellation_scheduled') ? @account.cancellation_date : @account.subscription.next_renewal_at.to_fs(:long_day).squeeze(' ')
    translation_attrs = email_subject_hash[1] || {}
    translation_attrs = { next_renewal_at: next_update_at } if REMINDER_EMAIL_TYPE.include?(action_name)
    translation_attrs[:product_name] = SubscriptionPlan::PRODUCT_DISPLAY_NAMES_BY_CLOUD[:esm] if @account.esm_cloud_type?
    return email_subject_hash[0], translation_attrs
  end

  def current_language
    User.current&.language || Account.current&.language || I18n.default_locale
  end

  private
    def setup_email(to, subject, from = AppConfig['billing_email'], account_id, mail_type)
      @headers = {
        :subject  => subject,
        :to       => to.respond_to?(:email) ? to.email : to,
        :from     => from.respond_to?(:email) ? from.email : from , 
        :sent_on  => Time.now
      }
      @headers.merge!(make_header(mail_type, account_id, TRANSACTION))
    end

    def setup_bcc(bcc = nil)
      @headers[:bcc] = bcc || AppConfig['sub_bcc_email'][Rails.env] if Rails.env.production?
    end

  def mail(headers = {}, &block)
    I18n.with_locale(current_language) do
      super(headers, &block)
    end
  end

  def current_pod
    CommonConstants::POD_NAME_REGION_MAP[PodConfig['CURRENT_POD']]
  end
  
end
