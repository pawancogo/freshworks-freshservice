# frozen_string_literal: true

class Freshid::V2::UsersMigration < BaseWorker
  include Freshid::SnsErrorNotificationExtensions
  include Account::PayloadHelper
  include Freshid::V2::MigrationHelper

  sidekiq_options queue: :freshid_agents_migration, retry: 0, backtrace: true, failures: :exhausted

  def perform(args = {})
    @account = Account.current
    return if @account.freshid_migration_in_progress?

    args.symbolize_keys!
    @revert_migration = args[:revert_migration] || false
    @from_msp = args[:from_msp]
    @sandbox_create = args[:sandbox_create]
    @sandbox_sync = args[:sandbox_sync]
    @org_domain = args[:org_domain]
    @prod_account_id = Thread.current[:account_clone] ? args[:source_account_id] : args[:prod_account_id]
    @account_clone = Thread.current[:account_clone]

    BaseRedis.set_key(Redis::RedisKeys.key(:freshid_migration, @account.id), (@revert_migration ? 'Disabling' : 'Enabling') + " freshid at #{Time.now.utc.to_i}")
    if @sandbox_sync
      migrate_sandbox_users(args)
    elsif @revert_migration
      revert_freshid_v2
    elsif @account_clone || @sandbox_create
      handle_freshid_v2_migration
    else
      migrate_account_and_users
    end

  rescue Exception => e
    log_migration_error('FRESHID_V2_USERS_MIGRATION_WORKER_ERROR', { revert_migration: @revert_migration }, e)
  ensure
    BaseRedis.remove_key(Redis::RedisKeys.key(:freshid_migration, @account.id))
  end

  private

  def migrate_sandbox_users(args)
    # getting import mapper info here.
    # Model -> sandbox_id: prod_id
    new_user_ids = args[:User]&.values
    return if new_user_ids.blank?
    batch_size = 200
    @account.users.where(id: new_user_ids).find_in_batches(batch_size: batch_size) do |users|
      users.each { |user| migrate_user_to_freshid_v2(user) }
      sleep(3) if users.count == batch_size
    end
  end

  def migrate_account_and_users
    handle_freshid_v2_account
    perform_migration_changes
    # Migrate Agents and Requesters (including deleted requesters)
    batch_size = 200
    sleep_interval = 3.seconds
    @account.all_users.where(deleted: false).where.not(id: @admin_user.id).find_in_batches(batch_size: batch_size) do |users|
      users.each { |user| migrate_user_to_freshid_v2(user) }
      sleep(sleep_interval) if users.count == batch_size
    end
  rescue Exception => e
    log_migration_error('FRESHID_V2_MIGRATE_USERS_ERROR', {}, e)
  end

  # Account is already created in V2. Migrate users to FreshID V2.
  def handle_freshid_v2_migration
    perform_freshid_v2_migration(@account)
  rescue Exception => e
    log_migration_error('FRESHID_V2_ACCOUNT_USERS_MIGRATION_ERROR', {}, e)
  end

  def revert_freshid_v2
    handle_freshid_v2_account
    perform_migration_changes

    @account.authorizations.preload(:user).where(provider: Freshid::Constants::FRESHID_PROVIDER).find_each do |auth|
      run_in_transaction do
        auth.user&.freshid_user_id = nil
        auth.user&.clear_password_field
        auth.destroy
      end
    end
  rescue Exception => e
    log_migration_error('FRESHID_V2_REVERT_USERS_ERROR', {}, e)
  end

  def handle_freshid_v2_account
    @account.set_freshid_v2_flag(!@revert_migration)
    if @revert_migration
      return if @account.freshid_account_id.eql?('0')
      # Destroy FreshID v2 account, This will unmap users and account in FreshID v2
      Freshid::V2::Models::Account.new({domain: @account.full_domain}).destroy(@account.organisation_domain)

      run_in_transaction do
        @account.update_attribute(:freshid_account_id, '0')
        @account.send(:destroy_org_acct_mapping)
        @account.clear_organisation_from_cache

        if @account.features_included?(:fr_project)
          @account.features.send(:fr_project).destroy
          reset_requester_licenses
          extend(DropFeatureDataMethods).safe_send(:drop_fr_project_data, @account)
          # on moving to msp mode, the fr_project feature will be scrapped and the project_feature will be provided for the appropriate plans
          @account.features.project.create
        end

        if @account.fr_app.present? && !@account.features_included?(:freshrelease) && SubscriptionPlan::PM_PLANS.exclude?(@account.plan_name)
          # this means the account previously had new gen pm and was donwgraded
          # clean up the retained freshrelease bundle account information
          extend(DropFeatureDataMethods).safe_send(:drop_fr_project_data, @account)
        end
      end
    else
      user = User.current
      @admin_user = @account.send(:acct_admin) || @account.roles.account_admin_role.users.first
      return if !@account.freshid_account_id.eql?('0') && !@sandbox_create && !Thread.current[:account_clone]
      @admin_user.make_current
      # Create FreshID v2 org_account_user
      @account.org_domain = @org_domain
      account_creator = @account.create_freshid_v2_account(@admin_user)
      # Transactions
      run_in_transaction do
        raise(ActiveRecord::Rollback, 'FRESHID V2 account not created') unless (@account.create_freshid_v2_org_and_org_account_mapping(account_creator.organisation, account_creator.account.id) if account_creator)
        @account.set_freshid_account_id(account_creator.account.id)
        @account.enable_freshid_phase3! if (@sandbox_create && prod_account_freshid_phase3_enabled?(@prod_account_id)) || Thread.current[:account_clone]
        map_sandbox_account_to_entrypoint(account_creator.organisation.domain, account_creator.account.id) if @sandbox_create
        subscription = @account.subscription_from_cache
        new_gen_pm_eligible_msp_customer = @from_msp.present? && subscription.trial? && subscription.fr_project_plan?

        if Thread.current[:synergy_signup] || new_gen_pm_eligible_msp_customer
          @account.remove_feature(:project) # remove old gen pm
          extend(DropFeatureDataMethods).safe_send(:drop_freshrelease_data, @account) # drop freshrelease v2 data
          @account.add_feature(:fr_project)
          @account.clear_account_features_cache
        end
        # Save Admin user Authorizations
        @admin_user.update_from_freshid = true
        @admin_user.save!
      end
      @admin_user.enqueue_activation_email unless @sandbox_create || Thread.current[:account_clone]
      user.make_current
    end
  end

  def map_sandbox_account_to_entrypoint(org_domain, freshid_account_id)
    begin
      prod_account_entrypoint_id = entrypoint_id_for_main_portal(@prod_account_id)
      return if prod_account_entrypoint_id.nil?
      entrypoint_info = Freshid::V2::Models::Entrypoint.find_by_id(prod_account_entrypoint_id, org_domain)
      Freshid::V2::Models::Entrypoint.new.update(build_entrypoint_info(entrypoint_info, freshid_account_id), org_domain)
    rescue => exception
      error_msg = ":::: ERROR - Unable to map sandbox account to entrypoint id : #{@prod_account_id}"
      NewRelic::Agent.notice_error(exception, {custom_params: {description: error_msg}})
      Rails.logger.error("#{error_msg} - Exception message: #{exception.inspect}")
    end
  end

  def entrypoint_id_for_main_portal(prod_account_id)
    account = Account.current
    main_portal_entrypoint_id = nil
    begin
      Sharding.select_shard_of(prod_account_id) do
        prod_account = Account.fetch_by_id(prod_account_id).make_current
        main_portal_entrypoint_id = prod_account.main_portal.entrypoint_id
      end
    rescue => exception
      error_msg = ":::: ERROR - Unable to fetch main portal entrypoint id during sandbox creation: #{prod_account_id}"
      NewRelic::Agent.notice_error(exception, {custom_params: {description: error_msg}})
      Rails.logger.error("#{error_msg} - Exception message: #{exception.inspect}")
    end
    account.make_current
    main_portal_entrypoint_id
  end

  def build_entrypoint_info(entrypoint_info, sandbox_freshid_account_id)
    account_ids = entrypoint_info.accounts.map { |account| account[:id] }
    account_ids << sandbox_freshid_account_id.to_s
    {entrypoint_id: entrypoint_info.entrypoint_id,
     title: entrypoint_info.title,
     slug: entrypoint_info.slug,
     portal_ids: entrypoint_info.portals.map { |portal| portal[:id] },
     account_ids: account_ids,
     modules: entrypoint_info.modules,
     user_type: entrypoint_info.user_type,
     update_mask: ['modules.enabled', 'modules.entrypoint_id']
    }
  end

  def perform_migration_changes
    run_in_transaction do
      modify_users_password_policy
      modify_password_reset_email_notification
      modify_user_invitation_email_notification
      modify_sso_settings
    end
  rescue Exception => e
    log_migration_error('FRESHID_V2_SETTINGS_ERROR', { revert_migration: @revert_migration }, e)
  end

  def modify_users_password_policy
    if @revert_migration
      @account.build_default_password_policy(PasswordPolicy::USER_TYPE[:agent]).save!
      @account.build_default_password_policy(PasswordPolicy::USER_TYPE[:contact]).save!
    else
      @account.contact_password_policy&.destroy
      @account.agent_password_policy&.destroy
    end
  end

  def modify_password_reset_email_notification
    password_reset_email_notification = @account.email_notifications.find_by(notification_type: EmailNotification::PASSWORD_RESET)
    password_reset_email_notification&.update(agent_notification: @revert_migration, requester_notification: @revert_migration)
  end

  def modify_user_invitation_email_notification
    user_invitation_email_notification = @account.email_notifications.find_by(notification_type: EmailNotification::USER_INVITATION_FRESHID)
    if @revert_migration
      user_invitation_email_notification&.destroy
    else
      @account.email_notifications.create!(
          notification_type: EmailNotification::USER_INVITATION_FRESHID,
          agent_notification: true,
          agent_template: Itil::EmailNotificationConstants::AGENT_INVITE_NOTIFICATION[:agent_template],
          agent_subject_template: Itil::EmailNotificationConstants::AGENT_INVITE_NOTIFICATION[:agent_subject_template],
          requester_notification: true,
          requester_template: Itil::EmailNotificationConstants::REQUESTER_INVITE_NOTIFICATION[:requester_template],
          requester_subject_template: Itil::EmailNotificationConstants::REQUESTER_INVITE_NOTIFICATION[:requester_subject_template]
      ) unless user_invitation_email_notification.present?
    end
  end

  def modify_sso_settings
    return if @revert_migration
    @account.main_portal_from_cache.update(sso_enabled: false, sso_options: nil) if @account.main_portal.sso_enabled
  end

  def migrate_user_to_freshid_v2(user)
    user.create_freshid_v2_user
    user.update_from_freshid = true
    user.save!
    user.enqueue_activation_email if ( !@sandbox_create && !Thread.current[:account_clone] ) && (!user.deleted && !user.blocked)
  rescue Exception => e
    log_migration_error('FRESHID_V2_USER_CREATION_ERROR', { u: user.id, email: user.email }, e)
  end

  def run_in_transaction
    @account.transaction do
      yield
    end
  end

  def log_migration_error(message, args, exception)
    args.merge!({account_id: @account&.id, domain: @account&.full_domain})
    error_message = "#{message} :: "
    args.each { |key, value| error_message += "#{key}=#{value}, " }
    error_message += "error=#{exception.inspect}, backtrace=#{exception.backtrace}"
    Rails.logger.error error_message
    notify_error(message, args, exception)
  end

  def reset_requester_licenses
    # remove fr_project cost from chargebee and reset license count
    # normally, the above action are preformed as part of the plan change process
    # this is being done here because the fr_project feature is being dropped without any plan change

    subscription = @account.subscription
    subscription.update_columns(requester_pm_total_licenses: 0)
    @account.subscription.reload
    subscription.safe_send(:clear_account_susbcription_cache)

    begin
      Billing::Service::SubscriptionService.remove_addon(SubscriptionPlan::FR_PROJECT_ADDON_INFO[:addon_id])
      @account.remove_scheduled_subscription
    rescue => exception
      error_msg = ":::: ERROR - Chargebee update to remove FR PROJECT addon after MSP migration failed for account id: #{@account.id}"
      NewRelic::Agent.notice_error(exception, {custom_params: {description: error_msg}})
      Rails.logger.error("#{error_msg} - Exception message: #{exception.inspect}")
    end
  end

  def prod_account_freshid_phase3_enabled?(prod_acc_id)
    account = Account.current
    freshid_phase3_enabled = false
    begin
      Sharding.select_shard_of(prod_acc_id) do
        prod_account = Account.fetch_by_id(prod_acc_id).make_current
        freshid_phase3_enabled = prod_account.freshid_phase3_enabled?
      end
    rescue => exception
      error_msg = ":::: ERROR - Unable to fetch prod account id during sandbox creation in prod_account_freshid_phase3_enabled? check: #{prod_acc_id}"
      NewRelic::Agent.notice_error(exception, {custom_params: {description: error_msg}})
      Rails.logger.error("#{error_msg} - Exception message: #{exception.inspect}")
    end
    account.make_current
    freshid_phase3_enabled
  end
end
