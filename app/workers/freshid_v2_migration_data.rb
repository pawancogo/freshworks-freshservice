# frozen_string_literal: true
class FreshidV2MigrationData < BaseWorker
  sidekiq_options queue: :scripts

  CSV_HEADERS = ['Account ID', 'Account Name', 'Account URL', 'Plan', 'Subscription State', 'Freshid Version', 'Sandbox account', 'Account Mode', 'Migration Plan']

  def perform(args)
    if args[:email].nil?
      set_fid_v2_unmigrated_accounts_count
    else
      @email_to = args[:email]
      csv_string = CSV.generate do |csv|
        csv << CSV_HEADERS
        fetch_fid_v2_unmigrated_accounts_data(csv)
      end
      send_fid_v2_migration_data_mail(csv_string)
      BaseRedis.srem(Redis::RedisKeys::FID_V2_UNMIGRATED_DATA_EMAIL_LIST, @email_to)
    end
  end

  private

  def set_fid_v2_unmigrated_accounts_count
    initialize_fid_v2_unmigrated_count
    find_fid_v2_unmigrated_accounts_count
    fid_v2_unmigrated_count = { eng_initiated_sd_v0_count: @eng_initiated_sd_v0_count, eng_initiated_sd_v1_count: @eng_initiated_sd_v1_count, eng_initiated_msp_v0_count: @eng_initiated_msp_v0_count,
                                 eng_initiated_msp_v1_count: @eng_initiated_msp_v1_count, eng_initiated_multi_acc_v1_count: @eng_initiated_multi_acc_v1_count,
                                 self_serv_enabled_sd_v0_count: @self_serv_enabled_sd_v0_count, self_serv_enabled_sd_v1_count: @self_serv_enabled_sd_v1_count, self_serv_enabled_msp_v0_count: @self_serv_enabled_msp_v0_count,
                                 self_serv_enabled_msp_v1_count: @self_serv_enabled_msp_v1_count, self_serv_enabled_multi_acc_v1_count: @self_serv_enabled_multi_acc_v1_count,
                                 self_serv_not_enabled_sd_v0_count: @self_serv_not_enabled_sd_v0_count, self_serv_not_enabled_sd_v1_count: @self_serv_not_enabled_sd_v1_count,
                                 self_serv_not_enabled_msp_v0_count: @self_serv_not_enabled_msp_v0_count, self_serv_not_enabled_msp_v1_count: @self_serv_not_enabled_msp_v1_count,
                                 self_serv_not_enabled_multi_acc_v1_count: @self_serv_not_enabled_multi_acc_v1_count, suspended_sd_v0_count: @suspended_sd_v0_count,
                                 suspended_sd_v1_count: @suspended_sd_v1_count, suspended_msp_v0_count: @suspended_msp_v0_count, suspended_msp_v1_count: @suspended_msp_v1_count,
                                 suspended_multi_acc_v1_count: @suspended_multi_acc_v1_count, sandbox_sd_v0_count: @sandbox_sd_v0_count, sandbox_sd_v1_count: @sandbox_sd_v1_count, sandbox_msp_v0_count: @sandbox_msp_v0_count,
                                sandbox_msp_v1_count: @sandbox_msp_v1_count, sandbox_multi_acc_v1_count: @sandbox_multi_acc_v1_count, last_updated_at: Time.now.utc}
    set_org_v2_unmigrated_count_in_redis(fid_v2_unmigrated_count)
  end

  def initialize_fid_v2_unmigrated_count
    @eng_initiated_sd_v0_count, @eng_initiated_sd_v1_count, @eng_initiated_msp_v0_count, @eng_initiated_msp_v1_count, @eng_initiated_multi_acc_v1_count = 0, 0, 0, 0, 0
    @self_serv_enabled_sd_v0_count, @self_serv_enabled_sd_v1_count, @self_serv_enabled_msp_v0_count, @self_serv_enabled_msp_v1_count, @self_serv_enabled_multi_acc_v1_count = 0, 0, 0, 0, 0
    @self_serv_not_enabled_sd_v0_count, @self_serv_not_enabled_sd_v1_count, @self_serv_not_enabled_msp_v0_count, @self_serv_not_enabled_msp_v1_count, @self_serv_not_enabled_multi_acc_v1_count = 0, 0, 0, 0, 0
    @suspended_sd_v0_count, @suspended_sd_v1_count, @suspended_msp_v0_count, @suspended_msp_v1_count, @suspended_multi_acc_v1_count = 0, 0, 0, 0, 0
    @sandbox_sd_v0_count, @sandbox_sd_v1_count, @sandbox_msp_v0_count, @sandbox_msp_v1_count, @sandbox_multi_acc_v1_count = 0, 0, 0, 0, 0
  end

  def find_fid_v2_unmigrated_accounts_count
    Sharding.run_on_all_replicas do
      AccountIterator.each(includes: [:portals, :main_portal], joins: [:subscription], conditions: ['freshid_account_id is null or freshid_account_id = 0'], select: ['accounts.*,subscriptions.state as subscription_state']) do |account|
        begin
          if account.is_sandbox?
            get_migration_state_for_sandbox_account(account)
          else
            shard_info = ShardMapping.fetch_by_account_id(account.id)
            if shard_info.status == 200
              if account.msp_enabled?
                get_migration_state_for_msp_account(account)
              elsif account.multi_account_msp_enabled?
                get_migration_state_for_multi_account_msp(account)
              else
                get_migration_state_for_service_desk_account(account)
              end
            end
          end
        rescue Exception => e
          Rails.logger.info("Error while loading migration data for account #{account.id} Error trace: #{e.inspect}")
        end
      end
    end
  end

  def get_migration_state_for_sandbox_account(account)
    begin
      prod_account_shard_info = ShardMapping.fetch_by_account_id(account.prod_account_id)
      if prod_account_shard_info.status == 200
        if account.multi_account_msp_enabled?
          @sandbox_multi_acc_v1_count += 1
        elsif account.msp_enabled?
          account.freshid_enabled? ? @sandbox_msp_v1_count += 1 : @sandbox_msp_v0_count += 1
        else
          account.freshid_enabled? ? @sandbox_sd_v1_count += 1 : @sandbox_sd_v0_count += 1
        end
      end
    rescue Exception => e
      Rails.logger.info("Error while loading migration state of sandbox account #{account.id} Error trace: #{e.inspect}")
    end
  end

  def set_org_v2_unmigrated_count_in_redis(fid_v2_unmigrated_count)
    BaseRedis.save_full_hash_in_key(Redis::RedisKeys::ORG_V2_UNMIGRATED_COUNT, fid_v2_unmigrated_count)
  end

  def get_migration_state_for_msp_account(account)
    if account.subscription_state != 'suspended'
      if account.portals.any? { |portal| portal.sso_enabled? }
        account.freshid_v2_sso_migration? ? (account.freshid_enabled? ? @self_serv_enabled_msp_v1_count += 1 : @self_serv_enabled_msp_v0_count += 1) : (account.freshid_enabled? ? @self_serv_not_enabled_msp_v1_count += 1 : @self_serv_not_enabled_msp_v0_count += 1)
      else
        account.freshid_enabled? ? @eng_initiated_msp_v1_count += 1 : @eng_initiated_msp_v0_count += 1
      end
    else
      account.freshid_enabled? ? @suspended_msp_v1_count += 1 : @suspended_msp_v0_count += 1
    end
  end

  def get_migration_state_for_service_desk_account(account)
    if account.subscription_state != 'suspended'
      if account.main_portal.sso_enabled?
        account.freshid_v2_sso_migration? ? (account.freshid_enabled? ? @self_serv_enabled_sd_v1_count += 1 : @self_serv_enabled_sd_v0_count += 1) : (account.freshid_enabled? ? @self_serv_not_enabled_sd_v1_count += 1 : @self_serv_not_enabled_sd_v0_count += 1)
      else
        account.freshid_enabled? ? @eng_initiated_sd_v1_count += 1 : @eng_initiated_sd_v0_count += 1
      end
    else
      account.freshid_enabled? ? @suspended_sd_v1_count += 1 : @suspended_sd_v0_count += 1
    end
  end

  def get_migration_state_for_multi_account_msp(account)
    if account.subscription_state != 'suspended'
      if org_accounts_has_sso_enabled?(account)
        account.freshid_v2_sso_migration? ? @self_serv_enabled_multi_acc_v1_count += 1 : @self_serv_not_enabled_multi_acc_v1_count += 1
      else
        @eng_initiated_multi_acc_v1_count += 1
      end
    else
      @suspended_multi_acc_v1_count += 1
    end
  end

  def org_accounts_has_sso_enabled?(account)
    sso_enabled = false
    return if account.organisation.nil?
    msp_org_accounts = account.organisation.org_accounts
    msp_org_accounts.each do |msp_org_account|
      Sharding.select_shard_of(msp_org_account.account_id) do
        acc = Account.fetch_by_id(msp_org_account.account_id).make_current
        sso_enabled = true if acc.multi_account_msp_enabled? && acc.portals.any? { |portal| portal.sso_enabled? }
        Account.reset_current
      end
    end
    account.make_current
    sso_enabled
  end

  def fetch_fid_v2_unmigrated_accounts_data(csv)
    Sharding.run_on_all_replicas do
      AccountIterator.each(includes: [:portals, :main_portal, {subscription: [:subscription_plan]}], joins: [:subscription],  conditions: ['freshid_account_id is null or freshid_account_id = 0']) do |account|
        begin
          prod_account_shard_info = account.is_sandbox? ? ShardMapping.fetch_by_account_id(account.prod_account_id) : ShardMapping.fetch_by_account_id(account.id)
          if prod_account_shard_info.status == 200
            account_data = []
            account_data += [account.id, account.name.gsub(',', ' '), account.full_domain, account.subscription.subscription_plan.display_name, account.subscription.state, find_freshid_version(account), account.is_sandbox?]
            if account.is_sandbox?
              account_data.push(*fetch_account_mode_and_migration_plan_for_sandbox(account))
            else
              account_data.push(*fetch_account_mode_and_migration_plan(account))
            end
            csv << account_data
          end
        rescue Exception => e
          Rails.logger.info("Error while loading migration data for account #{account.id} Error trace: #{e.inspect}")
        end
      end
    end
  end

  def find_freshid_version(account)
    account.freshid_enabled? ? 'FreshID V1' : 'FreshID V0'
  end

  def fetch_account_mode_and_migration_plan(account)
    if account.multi_account_msp_enabled?
      account_mode = 'Multi-Account MSP Mode'
      migration_plan = org_accounts_has_sso_enabled?(account) ? (account.freshid_v2_sso_migration? ? 'Self-service migration UI enabled' : 'Self-service migration UI not enabled') : 'Eng Initiated Migration'
    elsif account.msp_enabled?
      account_mode = 'Single Account MSP Mode'
      migration_plan = (account.portals.any? { |portal| portal.sso_enabled? }) ? (account.freshid_v2_sso_migration? ? 'Self-service migration UI enabled' : 'Self-service migration UI not enabled') : 'Eng Initiated Migration'
    else
      account_mode = 'Service Desk Mode'
      migration_plan = account.main_portal.sso_enabled? ? (account.freshid_v2_sso_migration? ? 'Self-service migration UI enabled' : 'Self-service migration UI not enabled') : 'Eng Initiated Migration'
    end
    return account_mode, migration_plan
  end

  def fetch_account_mode_and_migration_plan_for_sandbox(account)
    if account.multi_account_msp_enabled?
      account_mode = 'Multi-Account MSP Mode'
      migration_plan = (account.freshid_v2_sso_migration? ? 'Self-service migration UI enabled' : get_migration_plan_for_main_account(account, :multi_acc))
    elsif account.msp_enabled?
      account_mode = 'Single Account MSP Mode'
      migration_plan = (account.freshid_v2_sso_migration? ? 'Self-service migration UI enabled' : get_migration_plan_for_main_account(account, :msp_mode))
    else
      account_mode = 'Service Desk Mode'
      migration_plan = (account.freshid_v2_sso_migration? ? 'Self-service migration UI enabled' : get_migration_plan_for_main_account(account, :sd_mode))
    end
    return account_mode, migration_plan
  end

  def get_migration_plan_for_main_account(account, account_mode)
    migration_plan = nil
    begin
      prod_account_id = account.prod_account_id
      Sharding.select_shard_of(prod_account_id) do
        prod_account = Account.fetch_by_id(prod_account_id).make_current
        if account_mode.eql?(:multi_acc)
          migration_plan = org_accounts_has_sso_enabled?(prod_account) ? 'Self-service migration UI not enabled' : 'Eng Initiated Migration'
        elsif account_mode.eql?(:msp_mode)
          migration_plan = (prod_account.portals.any? { |portal| portal.sso_enabled? }) ? 'Self-service migration UI not enabled' : 'Eng Initiated Migration'
        else
          migration_plan = prod_account.main_portal.sso_enabled? ? 'Self-service migration UI not enabled' : 'Eng Initiated Migration'
        end
        Account.reset_current
      end
    rescue Exception => e
      Rails.logger.info("Error while loading migration plan of sandbox account #{account.id} Error trace: #{e.inspect}")
    end
    migration_plan
  end

  def send_fid_v2_migration_data_mail(csv_string)
    gen_date_str = Time.now.to_fs(:short_day).strip.tr(' ', '_')
    pod_reg = CommonConstants::POD_REGION_MAPPINGS[PodConfig['CURRENT_REGION']]
    mail_args = { content: '<p>Please find the Org V2 Unmigrated Accounts data attached</p>', to: @email_to,
                  from: Freshservice::Support.email, subject: "[Freshservice-#{pod_reg}]: Org V2 Unmigrated Accounts Data - #{gen_date_str}" }
    mail_args[:csvs] = { "unmigrated_account_details_#{pod_reg}_#{gen_date_str}.csv" => csv_string }
    CustomMailer.post(mail_args).deliver_custom
  end
end
