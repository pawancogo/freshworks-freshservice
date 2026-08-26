# frozen_string_literal: true

class Freshid::V2::SsoMigration < BaseWorker
  include Freshid::SnsErrorNotificationExtensions
  include Freshid::V2::MigrationHelper
  include FormatDates

  sidekiq_options queue: :freshid_agents_migration, retry: 0, backtrace: true, failures: :exhausted

  def perform(args = {})
    if args[:enable_sso_migration]
      args[:account_ids].each do |account_id|
        Sharding.select_shard_of(account_id) do
          org_domain = args.dig(:account_org_map, account_id.to_s)
          account = Account.fetch_by_id(account_id).make_current
          account.multi_account_msp_enabled? ? v2_sso_migration_enable_for_multi_account_msp(account, org_domain) : v2_sso_migration_enable(account, org_domain)
          Account.reset_current
        end
      end
    elsif args[:migrate_account]
      Account.current.multi_account_msp_enabled? ? migrate_v2_account_for_multi_account_msp(Account.current) : migrate_v2_account(Account.current)
    end
  end

  private

  def migrate_v2_account(account)
    @freshid_account_id = account.freshid_v2_sso_migration_details[:freshid_account_id]
    perform_freshid_v2_migration(account, false, true)
    return unless account.has_sandbox?
    sandbox_account_id = account.sandbox_account_id
    Sharding.select_sandbox_shard do
      sandbox_account = Account.fetch_by_id(sandbox_account_id).make_current
      @freshid_account_id = sandbox_account.freshid_v2_sso_migration_details[:freshid_account_id]
      perform_freshid_v2_migration(sandbox_account, false, true)
      Account.reset_current
    end
    account.make_current
  end

  def migrate_v2_account_for_multi_account_msp(account)
    org_accounts = account.organisation.org_accounts
    org_accounts.each do |org_account|
      account_id = org_account.account_id
      Sharding.select_shard_of(account_id) do
        msp_org_account = Account.fetch_by_id(account_id).make_current
        migrate_v2_account(msp_org_account) if msp_org_account.freshid_v2_sso_migration? && !msp_org_account.freshid_org_v2_enabled? && !msp_org_account.is_sandbox?
      end
    end
    mig_cleanup_for_multi_account_msp(account, true)
    account.make_current
  end

  def v2_sso_migration_enable(account, org_domain = nil)
    enable_sso_migration(account, org_domain)
    return unless account.has_sandbox?
    sandbox_account_id = account.sandbox_account_id
    org_domain = account.organisation_domain
    Sharding.select_sandbox_shard do
      sandbox_account = Account.fetch_by_id(sandbox_account_id).make_current
      enable_sso_migration(sandbox_account, org_domain)
    end
  end

  def v2_sso_migration_enable_for_multi_account_msp(account, org_domain)
    return if account.freshid_v2_sso_migration?
    v2_sso_migration_enable(account, org_domain)
    # need to send mail only to users who has admin_tasks privilege in all accounts in msp_org.
    migrate_admin_users(account)
    # to create accounts in the same msp org
    org_domain ||= account.organisation_domain
    return if org_domain.nil?
    org_accounts = account.organisation.org_accounts
    org_accounts.each do |org_account|
      account_id = org_account.account_id
      Sharding.select_shard_of(account_id) do
        msp_org_account = Account.fetch_by_id(account_id).make_current
        v2_sso_migration_enable(msp_org_account, org_domain) if !msp_org_account.freshid_org_v2_enabled? && !msp_org_account.freshid_v2_sso_migration? && !msp_org_account.is_sandbox?
      end
    end
  end

  def enable_sso_migration(account, org_domain = nil)
    begin
      account.enable_freshid_v2_sso_migration!
      org_domain = create_org_for_account(account, org_domain)
      migrate_admin_users(account) unless account.multi_account_msp_enabled?
      migrate_portals(account, org_domain)
      last_date = Date.today + 1.month
      account.add_freshid_v2_sso_migration_details(:last_date, date_in_account_format(last_date, :short_day))
    rescue => e
      error_msg = "Exception while initializing SSO migration changes for account - #{account.full_domain}\n Message - #{e.message}\n Backtrace - #{e.backtrace.join}"
      Rails.logger.info error_msg
      BaseRedis.remove_key(Redis::RedisKeys.key(:freshid_v2_migration, account.id))
      unless account.multi_account_msp_enabled?
        account.clear_freshid_v2_sso_migration!
        clear_org_details(account, org_domain)
      end
    end
  end

  def clear_org_details(account, org_domain)
    unless org_domain.nil?
      fid_account = Freshid::V2::Models::Account.new(domain: account.full_domain)
      fid_account.destroy(org_domain)
    end
    if account.is_prod?
      account.organisation&.destroy
    else
      org_account = account.organisation&.org_accounts&.find_by(account_id: account.id)
      org_account&.destroy
    end
    account.clear_organisation_from_cache
  end

  def migrate_portals(account, org_domain = nil)
    account.portals.exclude_main_portal.each do |portal|
      begin
        @migration_errors = []
        migrate_portals_to_v2(account, portal, org_domain)
        unless @migration_errors.empty?
          mail_body = "SSO Migration Errors \n"
          mail_body << @migration_errors.map { |migration_error| migration_error.join("\n") }.join("\n")
          send_mail(body: mail_body, subject: "Sub portals SSO Migration Errors - #{account.full_domain} - #{portal.portal_url}")
        end
      rescue => e
        error_msg = "Exception while migrating  Portal #{portal.id} in account - #{account.full_domain}\n  Message - #{e.message}\n Backtrace - #{e.backtrace.join}"
        Rails.logger.info error_msg
      end
    end
  end

  def migrate_portals_to_v2(account, portal, org_domain = nil)
    org_domain ||= account.organisation.domain
    entrypoint_info = create_entrypoint(account, portal, org_domain)
    response = create_portal_association(account, portal, entrypoint_info, org_domain) unless entrypoint_info.nil?
    if response.nil?
      entrypoint_info.destroy unless entrypoint_info.nil?
      data = {migration_status: {status: Portal::MIGRATION_STATUS_MAP[:not_matched], test_completed: false}}
    elsif portal.sso_enabled?
      data = {migration_status: {status: Portal::MIGRATION_STATUS_MAP[:not_verified], test_completed: false}}
    else
      data = {migration_status: {status: Portal::MIGRATION_STATUS_MAP[:matched], test_completed: true}}
    end
    portal.update_column(:preferences, portal.preferences.merge(data))
    portal.clear_portal_specific_cache(portal.main_portal, portal.account, portal.portal_url)
  end

  # rubocop:disable Rails/DynamicFindBy
  def create_org_for_account(account, org_domain = nil)
    admin_user = account.send(:acct_admin) || account.technicians.detect { |agent| agent.privilege?(:admin_tasks) }
    if org_domain.present?
      freshid_account = Freshid::V2::Models::Account.find_by_domain(account.full_domain, org_domain)
      account_creator = Freshid::V2::AccountCreator.new
      if freshid_account.present?
        organisation_hash = Freshid::V2::Models::Organisation.find_by_domain(org_domain)
        account_creator.organisation = Freshid::V2::Models::Organisation.new(organisation_hash)
        account_creator.account = freshid_account
        account.org_domain = account_creator.organisation.domain
      else
        account_creator.create_in_existing_org(account.freshid_attributes, org_domain)
        if account_creator.success?
          account.org_domain = account_creator.organisation.domain
        end
      end
    else
      account_creator = account.create_freshid_v2_account(admin_user)
    end
    if account.multi_account_msp_enabled?
      update_freshid_v2_org_details(account, account_creator.organisation)
      account.block_org_transfer(account_creator.organisation.domain)
    else
      account.create_freshid_v2_org_and_org_account_mapping(account_creator.organisation, account_creator.account.id)
    end
    account.update_attribute(:freshid_account_id, nil)
    account.add_freshid_v2_sso_migration_details(:freshid_account_id, account_creator.account.id)
    @freshid_account_id = account_creator.account.id
    account_creator&.organisation&.domain
  end
  # rubocop:enable Rails/DynamicFindBy

  def update_freshid_v2_org_details(account, freshid_organisation)
    if account.is_sandbox? && account.organisation.nil?
      create_org_account_mapping_for_sandbox(account)
    else
      org = account.organisation
      return if org.domain == freshid_organisation.domain
      BaseRedis.set_key(Redis::RedisKeys.key(:freshid_v1_org, freshid_organisation.domain), org.org_uid)
      org.update(org_uid: freshid_organisation.id, domain: freshid_organisation.domain, alternate_domain: freshid_organisation.alternate_domain, name: freshid_organisation.name)
    end
  end

  def create_org_account_mapping_for_sandbox(account)
    begin
      prod_account_id = account.prod_account_id
      Sharding.select_shard_of(prod_account_id) do
        prod_account = Account.fetch_by_id(prod_account_id).make_current
        org_id = prod_account.organisation.id
        OrgAccount.create(org_id: org_id, account_id: account.id, freshid_account_id: account.freshid_account_id)
      end
    ensure
      account.make_current
    end
  end

  def migrate_admin_users(account)
    account.technicians.find_each(batch_size: 20) do |user|
      next unless (!account.multi_account_msp_enabled? && user.privilege?(:admin_tasks)) || (account.multi_account_msp_enabled? && user.admin_task_privilege_in_org_accounts?)
      org_domain = account.organisation.domain
      migrate_user_and_password(user, org_domain, true)
    end
  end
end
