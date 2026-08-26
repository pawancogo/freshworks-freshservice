module Freshid::V2::EventProcessorExtensions
  include SsoUtil
  include Freshid::V2::MspUtil
  include Freshid::V2::MigrationHelper

  def initialize(params)
    initialize_attributes(params)
  end

  def user_active?(user)
    ###### Overridden ######
    user.active? && user.primary_email&.verified?
  end

  def fetch_user_by_uuid(uuid)
    ###### Overridden ######
    Account.current.technicians.find_by_freshid_uuid(uuid)
  end

  def user_updated_event_callback
    ###### Overridden ######
    return true if skip_for_impersonated_update?
    # Continue with normal callback processing for other accounts/products
    @user.update_from_freshid = true
    if @user_params[:email] != @user.email
      user_mail = @user.account.user_emails.find_by(email: @user_params[:email])
      if user_mail.present?
        if user_mail.user_id == @user.id && user_mail.primary_role == false
          # if new email present as secondary for same user
          user_mail.user.reset_primary_email(user_mail.id)
        elsif user_mail.user_id != @user.id
          if user_mail.primary_role == false
            # if new email present as secondary for another user
            user_mail.destroy
          elsif  user_mail.primary_role == true && user_mail.user.deleted?
            # if new email present as primary for a deactivated user
            @user.update_freshid_user({email: @user.email})
            return
          end
        end
      end
    end
    @user.assign_attributes(user_info_hash(@user, @user_params))
    if @user.changed?
      Rails.logger.info "Updating user via callback #{@user_params.inspect}"
      user_updated = UserUpdateService.new({ user_obj: @user }).call
      @user.reload
    end
    @user.sync_secondary_emails_from_freshid(@user.email, true) unless @user.agent? || @user.system_user?
    user_updated
  end

  def user_info_hash(user, params)
    freshid_user_hash = super(user, params)
    freshid_user_hash.delete(:name)
    freshid_user_hash[:first_name] = params[:first_name]
    freshid_user_hash[:last_name] = params[:last_name]
    freshid_user_hash[:time_zone] = params[:timezone]
    freshid_user_hash[:language] = User::FRESHID_LANGUAGE_MAPPING[params[:locale].to_sym].presence if user.language != Language::ALPHA_LANGUAGE # if user's language already set as alpha via update, don't need to override the freshid language.
    freshid_user_hash
  end

  def user_meta_info_event_callback
    handle_saml_response_from_freshid(@user,@user_metadata)
  end

  def entrypoint_created_event_callback(params)
    ###### Overridden ######
    return unless params.dig(:entrypoint, :entrypoint_enabled).to_s.casecmp?('true')
    update_portals(params)
  end

  def entrypoint_updated_event_callback(params)
    ###### Overridden ######
    return unless params.dig(:entrypoint, :entrypoint_enabled).to_s.casecmp?('true')
    update_entrypoint_cleanup(update_portals(params).flatten.compact, params)
  end

  def entrypoint_deleted_event_callback(params)
    ###### Overridden ######
    update_portals(params)
  end

  def authentication_module_updated_event_callback(params)
    ###### Overridden ######
    update_mig_status_for_default_entrypoint(params)
    clear_password_policy_cache(params)
  end

  def clear_password_policy_cache(params)
    auth_module = params.dig(:authentication_module)
    organisation = Organisation.find_by(org_uid: auth_module.dig(:organisation_id))
    return unless organisation
    org_accounts = organisation.org_accounts
    org_accounts.each do |org_account|
      fetch_fsaccount(org_account.account_id) do |account|
        account.clear_org_password_policy_cache
      end
    end
  end

  def authentication_module_deleted_event_callback(params)
    ###### Overridden ######
    update_default_sso_for_portals(params)
  end

  def portal_created_event_callback(params)
    ###### Overridden ######
    update_portal_id(params, :portal_created)
  end

  def portal_updated_event_callback(params)
    ###### Overridden ######
    update_portal_id(params)
  end

  def account_org_reassigned_event_callback(params)
    # The event confirms transferring the account and its associated entities from the exporting organization to the importing organization.
    # The core identifiers, specifically the account ID , the entity's primary ID and their properties, will remain unchanged. Associated Entities included in the event logic are: WORKSPACE, PORTALS

    Rails.logger.info "account_org_reassigned_event_callback"
    return unless fid_v2_check(params, :ACCOUNT_ORG_REASSIGNED)
    account_organisation_mapped_event_helper(params)
  end

  def organisation_account_transferred_event_callback(params)
    return unless fid_v2_check(params, :ORGANISATION_ACCOUNT_TRANSFERRED)
    account_organisation_mapped_event_helper(params)
    update_bundle_id(params[:previous_data][:account], params[:account])
  end

  def account_organisation_mapped_event_callback(params)
    return unless fid_v2_check(params, :ACCOUNT_ORGANISATION_MAPPED)
    account_organisation_mapped_event_helper(params)
  end

  def account_organisation_mapped_event_helper(params)
    organisation_params = params[:organisation]
    account_params      = params[:account]
    account_domain      = account_params[:domain]
    return unless account_domain.include?(PRODUCT_DOMAIN)
    fetch_account_by_domain(account_domain) do |account|
      freshid_org = Freshid::V2::Models::Organisation.new(organisation_params)
      if account.multi_account_msp_enabled? && account.organisation.present?
        org = account.organisation
        update_freshid_v2_org_details(account, freshid_org) if org.domain != freshid_org.domain
      else
        next if account.organisation.present? && account.organisation.organisation_id.to_s == freshid_org.id
        organisation                = Freshid.organisation_class.find_or_create_from_freshid_org(freshid_org)
        account.organisation        = organisation
      end
      if account.freshid_v2_sso_migration?
        account.add_freshid_v2_sso_migration_details(:freshid_account_id, account_params[:id])
      else
        account.update_attribute(:freshid_account_id, account_params[:id])
      end
      post_migration(account, @event_type.to_sym)
    end
  end

  def update_freshid_v2_org_details(account, freshid_organisation)
    org = account.organisation
    BaseRedis.set_key(Redis::RedisKeys.key(:freshid_v1_org, freshid_organisation.domain), org.org_uid)
    org.update(org_uid: freshid_organisation.id, domain: freshid_organisation.domain, alternate_domain: freshid_organisation.alternate_domain, name: freshid_organisation.name)
    account.clear_organisation_from_cache
  end

  def post_migration(account, event_type = nil)
    perform_freshid_v2_migration(account) if event_type == :ACCOUNT_ORGANISATION_MAPPED
    return unless event_type == :ORGANISATION_ACCOUNT_TRANSFERRED || event_type == :ACCOUNT_ORG_REASSIGNED

    clear_entry_point_info(account)
    update_more_sso_configured(account)
  end

  def update_more_sso_configured(account)
    account.portals.each do |portal|
      portal.check_and_update_more_sso_configured
    end
  end

  def fid_v2_check(params, event_type)
    params ||= {}
    domain = params.dig(:account, :domain)
    return unless domain.present?
    fetch_account_by_domain(domain) do |account|
      if event_type == :ACCOUNT_ORGANISATION_MAPPED
        !account.freshid_org_v2_enabled? && !account.freshid_v2_sso_migration? && !(account.portals.any? { |portal| portal.sso_enabled? })
      elsif event_type == :ORGANISATION_ACCOUNT_TRANSFERRED || event_type == :ACCOUNT_ORG_REASSIGNED
        account.freshid_org_v2_enabled? || (account.freshid_v2_sso_migration? && !account.multi_account_msp_enabled?)
      end
    end
  end

  # Overring gem update method
  # Updating freshid_user_id column along with authorization entry.
  def update_user_uuid(new_uuid)
    super(new_uuid)
    @user.freshid_user_id = new_uuid
  end

  def self.prepended(base)
    class << base
      prepend ClassMethods
    end
  end

  # Checks if this callback should be skipped because it originated from our own update
  def skip_for_impersonated_update?
    impersonated_context = @payload&.dig(:impersonated_action_context)
    return false if impersonated_context.blank?

    account_id = impersonated_context[:account_id]
    user_id = impersonated_context[:user_id]

    if account_id.blank? || user_id.blank?
      Rails.logger.info "Missing account_id or user_id in impersonated_action_context - account_id: #{account_id}, user_id: #{user_id}"
      return false
    end

    if account_id.to_s == Account.current.id.to_s
      @user.sync_secondary_emails_from_freshid(@user.email, true) unless @user.agent? || @user.system_user?
      return true
    end

    false
  end

  # org bundle transfer override
  def update_bundle_id(previous_account_params, account_params)
    previous_account_params ||= {}
    account_params ||= {}
    domain = account_params[:domain] || previous_account_params[:domain]
    old_bundle_id = previous_account_params[:bundle_identifier]
    new_bundle_id = account_params[:bundle_identifier]
    return unless domain.present? && old_bundle_id.present?
    fetch_account_by_domain(domain) do |account|
      is_valid_bundle_change = old_bundle_id != new_bundle_id && account.freshid_bundle_id == old_bundle_id
      if is_valid_bundle_change
        account.update_column(:freshid_bundle_id, new_bundle_id)
        account.clear_cache
      end
    end
  end

  module ClassMethods
    def process_later(args)
      ###### Overridden ######
      GlobalSidekiqWorker.enqueue(Freshid::V2::ProcessEvents, args)
    end
  end
end
