class Account
  module FreshidMethods
   extend ActiveSupport::Concern

  include Freshid::V2::MigrationHelper
  config = YAML.load_file(Rails.root.join('config/freshid_v2.yml'))[Rails.env].symbolize_keys!
  BUNDLE_NAME = config[:bundle_name]
  BUNDLE_TYPE_IDENTIFIER = config[:bundle_type_identifier]
  ITSM_CLOUD_TYPE_IDENTIFIER = config[:itsm_cloud_type_identifier]
  ESM_CLOUD_TYPE_IDENTIFIER = config[:esm_cloud_type_identifier]
  ERROR_FRESHID_CREATE_BUNDLE = 'FRESH ID Bundle create/link anchor error'.freeze
  FRESHID_V2_FALLBACK_SUPPORTED_ERROR_CODES = [1, 2, 4, 8, 10, 13, 14].freeze
  def organisation_domain
    self.org_domain ||= organisation_from_cache&.domain
  end

  # FreshID v1 methods
  def create_freshid_org_and_account(org_details)
    return unless freshid_signup_allowed? && freshid_enabled?
    admin = acct_admin
    org_name = org_details[:org_name] || name
    response = org_details[:organisation_id].present? ?
        create_freshid_account_with_user_for_org(org_details[:organisation_id], org_details[:join_token]) :
        create_freshid_org_with_account_and_user(admin, org_details[:msp_acct], org_name)
    unless response
      errors.add(:base, I18n.t('msp_dashboard.org_creation_error'))
      return response
    end
    OrgAccount.create(org_id: @org.id, account_id: self.id )
    self.add_feature(:multi_account_msp)
    sync_user_info_from_freshid(admin, response)
  end

  # Create FreshID v1 account only
  def create_freshid_account
    freshid_acc = Freshid::Account.create(freshid_attributes)
    raise(ActiveRecord::Rollback, "FRESHID account not created") unless freshid_acc.present?
  end

  def create_freshid_account_with_user_for_org(org_id, join_token)
    @org = Organisation.find_by(org_uid: org_id)
    organisation = Freshid::Organisation.new(id: org_id)
    organisation.create_account(join_token, freshid_attributes)
  end

  def create_freshid_org_with_account_and_user(user, msp_acct, org_name)
    payload = { organisation: { name: org_name }, account: freshid_attributes, user: user.freshid_attributes }
    response = Freshid::Organisation.create(payload)
    return response unless response
    @org = Organisation.create(org_uid: response[:organisation][:id], msp_org: msp_acct.present?, name: response[:organisation][:name] )
    Rails.logger.debug " Organisation created in freshservice : #{@org.inspect}"
    response
  end

  def freshid_attributes
    { name: name, domain: full_domain, external_id: id.to_s, type: get_freshid_account_type}
  end

  def sync_user_info_from_freshid(user, response)
    user_info = response[:user]
    freshid_user = user_info.present? ? Freshid::User.new(response[:user]) : nil
    if freshid_user
      user.sync_profile_from_freshid(freshid_user)
      user.freshid = true
    end
    user.save
  end

  def freshid_migration_in_progress?
    BaseRedis.key_exists?(Redis::RedisKeys.key(:freshid_migration, id))
  end

  # Org v2 methods
  def freshid_integration_enabled?
    self.freshid_enabled? || self.freshid_org_v2_enabled?
  end

  def set_freshid_v2_signup_params(user, join_token)
    set_freshid_v2_flag(freshid_v2_signup_allowed?)
    @signup_user = user
    @signup_join_token = join_token
  end
 def set_freshid_v2_aloha_signup_params(organisation_id, org_name, org_domain, fid_account_id)
   @signup_organisation_id = organisation_id
   @signup_org_name = org_name
   @signup_org_domain = org_domain
   @signup_freshid_accountid = fid_account_id
 end

  def create_freshid_v2_org
    @account_creator = create_freshid_v2_account(@signup_user, @signup_join_token)
    raise OrgCreateError unless @account_creator
  end

  def create_org_mapping_and_enable_freshid_v2
    raise OrgCreateError unless create_freshid_v2_org_and_org_account_mapping(@account_creator&.organisation, @account_creator&.account&.id)
  end
  def create_freshid_v2_account(user, join_token=nil)
    freshid_v2_sso_migration = freshid_v2_sso_migration?
    return if !freshid_org_v2_enabled? && !freshid_v2_sso_migration
    # Delete Mapping at FID end if mapping is already present
    Account.delete_stale_mapping(full_domain) unless Rails.env.development?
    account_creator = Freshid::V2::AccountCreator.new
    if join_token
      # Create new account in existing org using join_token
      account_creator.create_in_existing_org(freshid_attributes, nil, join_token)
    elsif org_domain
      account_creator.create_in_existing_org(freshid_attributes, org_domain, nil)
    else
      # Create new org, account and user
      account_creator.create_in_new_org(freshid_org_attributes, freshid_attributes, user.freshid_attributes)
    end
    Rails.logger.info "FRESHID Organisation = #{account_creator.organisation.inspect}, Account = #{account_creator.account.inspect}, User = #{account_creator.user.inspect}"
    if account_creator.success?
      self.org_domain = account_creator.organisation.domain
      self.freshid_account_id = account_creator.account.id
      if login_with_alias?
        response = UserEmail.create_user_alias_label(account_creator.organisation&.domain, account_creator.organisation&.id, self)
        UserEmail.add_alias_labels_in_account_additional_settings(self, response) if response
      end
      return account_creator if freshid_v2_sso_migration
      user.account_admin = true
      # During New account singup in Existing Org, org_admin user will be mapped to New Account and returned in the response
      # If org_admin user and account_admin user are same, then sync user profile from FreshID V2. Otherwise, create user in FreshID V2 and sync
      # create_freshid_v2_user method will create and/or map user(map only if exists) to the Account in FreshID V2
      if account_creator.user&.email&.casecmp?(user&.email.to_s)
        user.sync_profile_from_freshid(account_creator.user)
      else
        user.create_freshid_v2_user(self.org_domain)
      end
      account_creator
    end
  end

   def check_org_accounts_feature(org_domain, match_type = :any?, &block)
     organisation = Organisation.find_by(domain: org_domain)
     return false if organisation.blank? || organisation.org_accounts.blank?

     organisation.org_accounts.send(match_type) do |org_account|
       account_id = org_account.account_id
       next false if account_id.blank?

       begin
         Sharding.select_shard_of(account_id) do
           block.call(account_id)
         end
       rescue StandardError => e
         Rails.logger.error("Error checking feature for account #{account_id}: #{e.inspect}")
         false
       end
     end
   end

  # Usage
   def org_accounts_has_multi_account_msp_enabled?(org_domain)
     check_org_accounts_feature(org_domain, :any?) { |account_id| Account.fetch_by_id(account_id).multi_account_msp_enabled? }
   end

   def itim_enabled_for_all_org_multi_account_msp?(org_domain)
     check_org_accounts_feature(org_domain, :all?) { |account_id| Account.fetch_by_id(account_id).itam_powered_from_device42? }
   end

  def create_freshid_v2_org_and_org_account_mapping(organisation, freshid_account_id)
    # In Aloha Signup, Org will be created by Aloha service
    if @signup_organisation_id.present?
      organisation = OpenStruct.new({ "id": @signup_organisation_id, "name": @signup_org_name, "domain": @signup_org_domain})
    end
      org = Organisation.find_or_create_from_freshid_org(organisation)
      org.update(msp_org: true) if multi_account_msp_signup? && BaseRedis.key_exists?(Redis::RedisKeys::MULTI_ACC_MSP_FRESHID_V2_SIGNUP_ENABLED)
      org.org_accounts << OrgAccount.new(account_id: id, freshid_account_id: freshid_account_id || @signup_freshid_accountid)
      org.new_record? ? org.save : true
  end

  def freshid_org_attributes
    { name: name, domain: domain, region_code: FRESHID_V2_REGION_CODE }
  end

  # end of FreshID org v2 methods

  def update_account_details_in_freshid()
    if freshid_org_v2_enabled?
      freshid_account_params = {}
      freshid_account_params[:name] = self.name if account_name_modified?
      freshid_account_params[:domain] = self.full_domain if account_full_domain_modified?

      account_details_params = { account_id: self.id,
                                 organisation_domain: self.organisation_domain,
                                 freshid_v2: true,
                                 freshid_account_params: freshid_account_params }
      account_details_params[:domain] = account_full_domain_modified? ? @all_changes[:full_domain].first : self.full_domain
      SidekiqWorker.enqueue(Freshid::AccountDetailsUpdate, account_details_params)
    else
      account_details_params = { name: self.name, account_id: self.id }
      account_details_params[:domain] = account_full_domain_modified? ? @all_changes[:full_domain].first : self.full_domain
      account_details_params[:new_domain] = account_full_domain_modified? ? self.full_domain : nil
      SidekiqWorker.enqueue(Freshid::AccountDetailsUpdate, account_details_params)
    end
  end

  def destroy_freshid_account
    account_params = {
        name: self.name,
        account_id: self.id,
        domain: self.full_domain,
        destroy: true
    }

    account_params.update({ freshid_v2: true, organisation_domain: organisation_domain }) if freshid_org_v2_enabled? || freshid_v2_sso_migration?
    GlobalSidekiqWorker.enqueue(Freshid::AccountDetailsUpdate, account_params)
  end

  alias_method :destroy_freshid_account_on_rollback, :destroy_freshid_account
  def destroy_freshid_account_on_rollback?
    (freshid_signup_allowed? && freshid_enabled?) || freshid_v2_signup_allowed?
  end

  def destroy_org_acct_mapping_on_rollback?
    (freshid_signup_allowed? && multi_account_msp_enabled?) || (freshid_v2_signup_allowed? && freshid_org_v2_enabled?)
  end

  def destroy_org_acct_mapping?
    multi_account_msp_enabled? || freshid_org_v2_enabled?
  end

  def update_freshid?
    freshid_integration_enabled? && (account_full_domain_modified? || account_name_modified?)
  end

  def freshid_signup_allowed?
    account_auth_mode.eql?(Freshid::V2::Constants::FRESHID_SIGNUP_VERSION_V1)
  end

  def freshid_v2_signup_allowed?
    account_auth_mode.eql?(Freshid::V2::Constants::FRESHID_SIGNUP_VERSION_V2)
  end

  def account_auth_mode
    @auth_mode ||= determine_auth_mode
  end

  def determine_auth_mode
    if Rails.env.test?
      freshid_version || "none"
    else
      Freshid::V2::Constants::FRESHID_SIGNUP_VERSION_V2
    end
  end

  def freshid_integration_signup_allowed?
    freshid_signup_allowed? || freshid_v2_signup_allowed?
  end

  def organisation_from_cache
    @cache_org_data ||= Organisation.fetch_by_account_id(id)
  end

  def process_msp_to_freshid_v2_migration(revert_migration = false)
    # FreshID account_id should not null and migration should not run
    return if !freshid_v2_key_exists? || freshid_migration_in_progress?

    if freshid_org_v2_enabled? && revert_migration
      # Account has FreshID v2 enabled and revert to MSP mode
      SidekiqWorker.enqueue(Freshid::V2::UsersMigration, { revert_migration: true})
    elsif !freshid_org_v2_enabled? && !revert_migration
      # Account has FreshID v2 disabled and migrate to FreshID V2. Enable Service desk mode
      SidekiqWorker.enqueue(Freshid::V2::UsersMigration, { from_msp: true })
    end
  end

  def org_details
    current_logged_in_user = User.current
    User.reset_current
    org_admin_user = get_org_admin_user
    unless org_admin_user
      current_logged_in_user&.make_current
      return
    end
    # Switch User.current to Org Admin.
    # Since freshid gem expects Org Admin in User.current
    org_admin_user.make_current
    token = Freshid::V2::Models::Organisation.join_token(organisation_domain)
    User.reset_current
    current_logged_in_user&.make_current
    { join_token: token, org_admin_user_email: org_admin_user.email }
  end

  def freshid_v2_migration_in_progress?
    freshid_v2_key_exists? && freshid_migration_in_progress?
  end

  def freshid_v2_key_exists?
    nil != freshid_account_id
  end

  def check_org_password_policy
    org_domain = organisation_domain
    return if org_domain.nil?
    credentials = Freshid::V2::Auth.refresh_client_access_token(org_domain).try(:credentials)
    token = credentials.access_token
    portal = main_portal_from_cache
    query_params = portal.entrypoint_id ? {entrypoint_id: portal.entrypoint_id.to_s} : {}
    policy_resp = HTTParty.get("https://#{org_domain}/api/v2/authentications", headers: { 'Authorization' => "Bearer #{token}" }, query: query_params)
    policy_resp.parsed_response['modules'].any? { |authentication| authentication['type'] == 'PASSWORD' && authentication['enabled'] }
  end

  def check_org_password_policy_from_cache
    org_pwd_policy_key = MemcacheKeys::ORG_PASSWORD_POLICY_ENABLED % {org_uid: organisation_from_cache&.org_uid}
    MemcacheKeys.fetch(org_pwd_policy_key) do
      begin
        check_org_password_policy
      rescue => e
        Rails.logger.info "Error while fetching password policy - #{e.message}"
      end
    end
  end

  def org_password_policy_enabled?
    check_org_password_policy_from_cache ? true : false
  end

  def clear_org_password_policy_cache
    org_pwd_policy_key = MemcacheKeys::ORG_PASSWORD_POLICY_ENABLED % {org_uid: organisation_from_cache&.org_uid}
    MemcacheKeys.delete_from_cache org_pwd_policy_key
  end

  def get_org_admin_user
    get_org_admin_users.first
  end

  def sandbox_or_account_clone?
    sandbox_account? || Thread.current[:account_clone]
  end

  def organisation=(new_org)
    if self.organisation
      org_account = self.organisation.org_accounts.find_by(account_id: self.id)
      old_org_id = org_account.org_id
      org_account.update_column(:org_id, new_org.id)
      update_org_for_csat(old_org_id)
    else
      new_org.org_accounts.create!(account_id: self.id)
    end
    clear_organisation_from_cache
    enqueue_update_citadel_for_org_change(new_org)
  end

  def enqueue_update_citadel_for_org_change(org)
    return if org.domain.blank? || id.blank?

    SidekiqWorker.enqueue(
      UpdateCitadel,
      {
        account_id: id,
        action: :update_account,
        metadata: {
          'fw-otel-organisation-domain' => org.domain,
          'fw-otel-freshid-account-id' => freshid_account_id,
          'fw-otel-organisation-id' => org.org_uid,
        }
      }
    )
  end

  def update_org_for_csat(old_org_id)
    SidekiqWorker.enqueue(::Csat::TenantWorker, action: :org_transfer, org_id: old_org_id) if Account.current.csat_survey_serv?
  end

  def clear_organisation_from_cache(account_id = id)
    key = MemcacheKeys.key(:organisation_by_account_id, account_id)
    MemcacheKeys.delete_from_cache key
    instance_variable_set("@cache_org_data", nil)
  end

  def freshid_v2_silent_migration_in_progress?
    return @freshid_v2_silent_migration if defined?(@freshid_v2_silent_migration)
    @freshid_v2_silent_migration = BaseRedis.key_exists?(Redis::RedisKeys.key(:freshid_v2_migration, id))
  end

  def upload_logo_to_freshid(user_uuid)
    upload_image_to_freshid(main_portal_from_cache.logo, user_uuid, :logo)
  end

  def upload_fav_icon_to_freshid(user_uuid)
    upload_image_to_freshid(main_portal_from_cache.fav_icon, user_uuid, :favicon)
  end

  def freshid_v2_sso_migration_details
    @freshid_v2_sso_migration_details ||= BaseRedis.get_full_hash(Redis::RedisKeys.key(:freshid_v2_sso_migration, id)).deep_symbolize_keys!
  end

  def add_freshid_v2_sso_migration_details(key, value)
    BaseRedis.add_to_hash(Redis::RedisKeys.key(:freshid_v2_sso_migration, id), key, value)
    @freshid_v2_sso_migration_details = nil
  end

  def set_freshid_v2_account_id(freshid_v2_account_id)
    BaseRedis.set_key((Redis::RedisKeys.key(:freshid_v2_account_id, id)), freshid_v2_account_id)
  end

  def get_freshid_v2_account_id
    BaseRedis.get_key(Redis::RedisKeys.key(:freshid_v2_account_id, id))
  end

  def get_org_admin_users
    freshid_account_id = freshid_v2_sso_migration? ? freshid_v2_sso_migration_details[:freshid_account_id] : Account.current.freshid_account_id
    response = Freshid::V2::Models::User.account_users(freshid_account_id, true)
    user_emails = response[:users].map { |user| user[:email] }
    users.where(email: user_emails)
  end

  def block_org_transfer(account_organisation_domain)
    Freshid::V2::Models::Account.new(domain: full_domain).update({account_transfer_enabled: false}, account_organisation_domain)
  end

  def get_config_mismatch_count_for_portals
    configuration_mismatch_count = 0
    if multi_account_msp_enabled?
      msp_org_accounts = organisation.org_accounts
      configuration_mismatch_count = get_config_mismatch_count_for_multi_account_msp(msp_org_accounts)
    elsif msp_enabled?
      configuration_mismatch_count += 1 if freshid_v2_sso_migration_details[:test_completed]&.to_bool == false
      portals.exclude_main_portal.each { |portal| configuration_mismatch_count += 1 unless portal.config_matched? }
    end
    configuration_mismatch_count
  end

  def get_config_mismatch_count_for_multi_account_msp(msp_org_accounts)
    configuration_mismatch_count = 0
    account = Account.current
    msp_org_accounts.each do |msp_org_account|
      Sharding.select_shard_of(msp_org_account.account_id) do
        begin
          acc = Account.fetch_by_id(msp_org_account.account_id).make_current
          next if !acc.multi_account_msp_enabled? || acc.is_sandbox?
          configuration_mismatch_count += 1 if acc.freshid_v2_sso_migration_details[:test_completed]&.to_bool == false
          acc.portals.exclude_main_portal.each { |portal| configuration_mismatch_count += 1 unless portal.config_matched? }
        ensure
          Account.reset_current_account
        end
      end
    end
    account.make_current
    configuration_mismatch_count
  end

  def create_bundle_and_update_account
    @bundle_id = Account.current.freshid_bundle_id
    create_bundle(organisation_domain, full_domain) unless @bundle_id
    Account.current.clear_cache # clearing cache to re-sync. As old cache will not have newly added column values
  rescue StandardError => e
    Rails.logger.error "#{ERROR_FRESHID_CREATE_BUNDLE}, #{e.inspect}"
    NewRelic::Agent.notice_error(e, {error_msg: ERROR_FRESHID_CREATE_BUNDLE})
    raise e
  rescue Exception => e
    Rails.logger.error "#{ERROR_FRESHID_CREATE_BUNDLE}, #{e.inspect}"
    NewRelic::Agent.notice_error(e, {error_msg: ERROR_FRESHID_CREATE_BUNDLE})
  end

  private

  def create_bundle(org_domain, account_domain)
    org_info = {domain: org_domain}
    Rails.logger.debug "Bundle Creation org_info : #{org_info.inspect}"
    bundle_info = construct_bundle_info(org_domain)
    response = Freshid::V2::Models::Bundle.create(org_info, bundle_info)
    Rails.logger.debug "Bundle Create API Response : #{response.inspect}"
    return unless response&.dig(:bundle)
    bundle = response[:bundle]
    @bundle_id = bundle[:id]
    account = Account.current
    account.freshid_bundle_id = @bundle_id
    account.update_columns(freshid_bundle_id: @bundle_id)
    Rails.logger.info "Bundle creation successful for account #{Account.current.id}"
    update_freshid_v2_account_bundle(account_domain, org_domain)
    SidekiqWorker.enqueue(Billing::UpdateBundleDetails, {}) unless Account.current.subscription.resync_bundle_id
  end

  def construct_bundle_info(org_domain)
    cloud_type_identifier = WorkspaceStrategies::Helpers::AccountSignup.fetch('cloud_type_identifier')
    if cloud_type_identifier
      Rails.logger.info "Bundle Creation cloud_type_identifier : #{cloud_type_identifier}"
      { domain: org_domain, bundle_type_identifier: BUNDLE_TYPE_IDENTIFIER, cloud_type_identifier: cloud_type_identifier, name: BUNDLE_NAME }
    else
      { domain: org_domain, bundle_type_identifier: BUNDLE_TYPE_IDENTIFIER, name: BUNDLE_NAME }
    end
  end

  def update_freshid_v2_account_bundle(account_domain, org_domain)
    freshid_account = Freshid::V2::Models::Account.new({domain: account_domain})
    update_params = {bundle_identifier: @bundle_id, anchor: true}
    update_account_response = freshid_account.update(update_params, org_domain)
    Rails.logger.debug "Bundle Updated in freshservice : #{update_account_response.inspect}"
    raise StandardError.new('FRESH_ID V2 Account Update Failure') if update_account_response.is_error && FRESHID_V2_FALLBACK_SUPPORTED_ERROR_CODES.include?(update_account_response.code)
    Rails.logger.info "Update freshid successful for account #{Account.current.id}"
  end

  def get_freshid_account_type
    mode.upcase.to_sym
  end

  class_methods do
    def delete_stale_mapping(account_domain = full_domain)
      Rails.logger.info "create_org_mapping_and_enable_freshid_v2: #{account_domain}"
      fid_org = Freshid::V2::Models::Organisation.find_account_by_domain(account_domain)
      return false if fid_org.blank?
      Freshid::V2::Models::Account.new(domain: account_domain).destroy(fid_org[:domain])
      $redis_others.del(Redis::RedisKeys::FRESHID_V2_ORG_CLIENT_CREDS_TOKEN_KEY % {organisation_domain: fid_org[:domain]})
      true
    end
  end
  end
end
