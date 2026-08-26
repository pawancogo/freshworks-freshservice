class User
  module FreshidMethods
     extend ActiveSupport::Concern

  include Freshid::V2::MigrationHelper

  FRESHID_V2_ATTRIBUTES = %i(email first_name last_name phone mobile job_title timezone locale alias)


  included do
  def store_user_access_token(token, key_expiry_time = nil, save_record = true)
    ## Overridden ##
    return if freshid_authorization.blank?
    freshid_authorization.access_token = token
    freshid_authorization.save! if save_record
  end


  def store_user_refresh_token(token, key_expiry_time = nil, save_record = true)
    ## Overridden ##
    return if freshid_authorization.blank?
    freshid_authorization.refresh_token = token
    freshid_authorization.save! if save_record
  end

  def cache_freshid_user_tokens(type, token, key_expiry_time = nil)
    ## Overridden ##
    type == :access_token ? store_user_access_token(token, key_expiry_time) : store_user_refresh_token(token, key_expiry_time)
  end

  def get_freshid_user_tokens_from_cache(type = :access_token)
    ## Overridden ##
    Rails.logger.debug("Accessing from DB - #{type.inspect} for User: #{id}")
    (type == :access_token) ? freshid_authorization&.access_token : freshid_authorization&.refresh_token
  end
  end

  def create_freshid_user
    return if deleted? || !freshid_enabled_agent? || freshid_v2_silent_migration_in_progress?
    Rails.logger.debug "FRESHID V1 Create User:: u=#{freshid_attributes}"
    freshid_user = ::Freshid::User.create(freshid_attributes)
    if freshid_user.present?
      sync_profile_from_freshid(freshid_user)
    else
      Rails.logger.debug "FRESHID V1 User Creation failed."
    end
  end

  def validate_aliases(u_emails, is_update, email_param = "")
    begin
      u_emails = [] if u_emails.nil?
      freshid_user = get_fid_user(email_param, freshid_uuid) if is_update
      result = taken_alias_and_emails(u_emails, freshid_user, is_update)
      errors.add(:base, I18n.t('user.errors.alias_passed_instead_email', alias_emails: result[:already_taken_alias].join(', '))) unless result[:already_taken_alias].empty?
      errors.add(:base, I18n.t("activerecord.errors.messages.email_not_unique", emails: result[:already_taken_emails].join(', '))) unless result[:already_taken_emails].empty?
      return result[:not_error]
    rescue => e
      Rails.logger.error "Error while validating secondary emails -> \n#{e.message}\n#{e.backtrace.join("\n\t")}"
      return false
    end
  end

  def check_and_create_alias_labels
    account = ::Account.current
    return if account.account_additional_settings.additional_settings.key? :alias_label
    res = ::UserEmail.create_user_alias_label account.organisation&.domain, account.organisation&.org_uid
    ::UserEmail.add_alias_labels_in_account_additional_settings account, res if res
  end

  # rubocop:disable Rails/DynamicFindBy, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
  def create_freshid_v2_user(org_domain = nil, user_email = nil)
    return if !self.class.freshid_v2_silent_migration_in_progress? && (!account.freshid_org_v2_enabled? || email.blank?)
    user_email = user_email || email
    self.name = name_from_email if !self.name.present?
    org_domain = account.organisation_domain if org_domain.nil?
    if account.login_with_alias? && (last_name.nil? || support_sign_up)
      response = ::Freshid::V2::Models::User.find_by_alias(user_email)
      user_email = response.email if response && response.email != user_email
      self.email = user_email
      self.primary_email.email = user_email
    end
    @alias_payload = {}
    if (!agent?) && account.login_with_alias?
      sec_emails = user_emails.select { |email_obj| !email_obj.primary_role? }
      sec_emails = sec_emails.map(&:email).uniq
      v2_user = ::Freshid::V2::Models::User.find_by_email(user_email)
      sec_emails_after_filter = filtered_alias(v2_user, sec_emails)
      validation = validate_aliases(sec_emails_after_filter, false)
      return false unless validation
      build_payload_if_existing_user_in_org(v2_user, sec_emails)
    end
    Rails.logger.debug "FRESHID V2 Creating user :: a=#{account_id}, u=#{id}, email=#{user_email}, org_domain=#{org_domain}"
    user_account_params = {account_identifier: account.freshid_account_id.to_s, show_in_omnibar: account.freshid_phase3_enabled? ? false : true, product_user_id: id.to_s, user_extensions: {helpdesk_agent: helpdesk_agent? ? 1 : 0}}
    if account.er_rbac_platform_integration?
      freshid_user = user_already_mapped_in_org? ? ::Freshid::V2::Models::User.find_by_email(user_email) : ::Freshid::V2::Models::User.create(freshid_attributes(user_email), org_domain, user_account_params)
    else
      product_workspace_ids_to_map = ::WorkspaceStrategies::Helpers::Agent.fetch('workspace_ids_to_map', self, account, account_mode: account.mode)
      freshid_user = user_already_mapped_in_org? ? Freshid::V2::Models::User.find_by_email(user_email) : ::Freshid::V2::Models::User.create(freshid_attributes(user_email), org_domain, user_account_params, product_workspace_ids_to_map)
    end
    errors.add(:base, message: I18n.t('activerecord.errors.messages.error_from_freshid'), code: :freshid_v2_user_not_found) and raise ActiveRecord::Rollback, "FRESHID REQUEST FAILED" if freshid_user.nil?

    # Increment permission version after successful user creation in FreshID
    # This tracks the initial propagation of product_user_id and helpdesk_agent to FreshID
    Users::Permissions::VersionManager.increment_if_successful(freshid_user) if freshid_user.present?

    sync_profile_from_freshid(freshid_user)
    upload_profile_image_to_freshid(org_domain, freshid_user.id, avatar_data) if avatar_data
    freshid_user
  end
  # rubocop:enable Rails/DynamicFindBy, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity

  def upload_profile_image_to_freshid(org_domain, user_uuid, image_data)
    url = "https://#{org_domain}/api/v2/images/migrate"
    token = get_client_credential_token(org_domain)
    params = { user_identifier: { id: user_uuid }, image: image_data }
    HTTParty.post(url, { body: params.to_json, headers: { 'Authorization' => "Bearer #{token}", 'Content-type' => 'application/json' } })
  end

  def delete_profile_image_in_freshid(org_domain, user_uuid)
    url = "https://#{org_domain}/api/v2/users/#{user_uuid}/images"
    token = get_client_credential_token(org_domain)
    HTTParty.delete(url, { headers: { 'Authorization' => "Bearer #{token}", 'Content-type' => 'application/json' } })
  end

  def update_profile_image_in_freshid(org_domain, user_uuid, image_data)
    # if image already present then calling the upload api gives image_already_exist error, so deleting and re-adding it
    delete_url = "https://#{org_domain}/api/v2/users/#{user_uuid}/images"
    token = get_client_credential_token(org_domain)
    HTTParty.delete(delete_url, { headers: { 'Authorization' => "Bearer #{token}", 'Content-type' => 'application/json' } })
    update_url = "https://#{org_domain}/api/v2/images/migrate"
    params = { user_identifier: { id: user_uuid }, image: image_data }
    HTTParty.post(update_url, { body: params.to_json, headers: { 'Authorization' => "Bearer #{token}", 'Content-type' => 'application/json' } })
  end

  def get_client_credential_token(org_domain)
    token = get_others_redis_key(::Redis::RedisKeys::FRESHID_V2_ORG_CLIENT_CREDS_TOKEN_KEY % {organisation_domain: org_domain})
    return token if token.present?
    credentials = ::Freshid::V2::Auth.refresh_client_access_token(org_domain).try(:credentials)
    credentials.access_token
  end
  def destroy_freshid_user(user_email = nil)
    return if freshid_authorization.blank? || (!freshid_integration_enabled_account? && !freshid_v2_silent_migration_in_progress?)
    remove_freshid_user(user_email)
    freshid_authorization.destroy
    self.password_salt = self.crypted_password = nil
  end

  def sync_profile_from_freshid(freshid_user)
    freshid_uid = freshid_user.kind_of?(::Freshid::V2::Models::User) ? freshid_user.id : freshid_user.uuid
    if freshid_authorization&.persisted?
      freshid_authorization.uid = freshid_uid
      if freshid_org_v2_enabled_account? || freshid_v2_silent_migration_in_progress?
        self.freshid_user_id = freshid_uid
        freshid_authorization.refresh_token = freshid_authorization.access_token = nil
      end
      freshid_authorization.save!
      Rails.logger.info "Updating Auth for #{freshid_uid}, #{freshid_authorization.inspect}"
    else
      self.freshid_authorization = build_freshid_authorization(uid: freshid_uid)
      self.freshid_user_id = freshid_uid if freshid_org_v2_enabled_account? || freshid_v2_silent_migration_in_progress?
      Rails.logger.info "Building Auth for #{freshid_uid}, #{freshid_authorization.inspect}"
    end
    freshid_user = ::Freshid::V2::Models::User.new({id: freshid_user.id }).update freshid_attributes.except(:email, :domain) || freshid_user if (freshid_org_v2_enabled_account? || freshid_v2_silent_migration_in_progress?) && transaction_include_any_action?([:create]) && change_in_fid_attributes?(freshid_user)
    assign_freshid_attributes_to_user(freshid_user)
    Rails.logger.info "FRESHID User created :: a=#{account_id}, u=#{id}, email=#{email}, uuid=#{freshid_uuid}"
  end

  def change_in_fid_attributes?(freshid_user)
    FRESHID_V2_ATTRIBUTES.each { |val| return true if freshid_attributes[val.to_sym] != freshid_user.safe_send(val.to_s) }
    false
  end

  # Class Methods
  class_methods do
    def freshid_user_class
      (Account.current.freshid_org_v2_enabled? || freshid_v2_silent_migration_in_progress?) ? ::Freshid::V2::Models::User : ::Freshid::User
    end

    def generate_freshid_profile_url(org_domain, user_uuid)
      "https://#{org_domain}/users-groups/users/#{user_uuid}/profile"
    end

    def freshid_v2_silent_migration_in_progress?
      Account.current&.freshid_v2_silent_migration_in_progress?
    end
  end

  # rubocop:disable Rails/DynamicFindBy, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
  def remove_freshid_user(user_email = nil)
    return if skip_freshid
    uid = @uuid || freshid_uuid
    return if uid.nil?
    # for forget user email is set to nil hence that scenario is handled @ here
    user_email = user_email || ((saved_changes? && saved_change_to_email?) ? saved_changes.dig(:email, 0) : (email_changed? ? changes.dig(:email, 0) : email))
    return if account.freshid_org_v2_enabled? && !user_already_mapped_in_org?(user_email)
    SidekiqWorker.enqueue(::Itil::DeleteAliasesFid, { user_email: user_email, forget_or_deactivate: true }) if ::Account.current&.login_with_alias? && !agent?
    self.freshid_user_id = nil if !transaction_include_any_action?([:destroy]) && (freshid_v2_silent_migration_in_progress? || freshid_org_v2_enabled_account?)
    freshid_user_model = self.class.freshid_user_class
    if freshid_v2_silent_migration_in_progress?
      freshid_user_model = ::Freshid::V2::Models::User.find_by_id(uid).present? ? ::Freshid::V2::Models::User : ::Freshid::User
    end
    success = freshid_user_model.new({ id: uid, uuid: uid, domain: account.full_domain}).destroy
    return if success
    errors.add(:base, I18n.t('activerecord.errors.messages.error_from_freshid'))
    raise ActiveRecord::Rollback, 'FRESHID REQUEST FAILED'
  end

  def freshid_attributes(user_email = nil)
    user_email = user_email || email
    freshid_first_name, freshid_middle_name, freshid_last_name = freshid_split_names
    freshid_properties = {
        first_name: freshid_first_name.presence,
        middle_name: freshid_middle_name.presence,
        last_name: freshid_last_name.presence,
        email: user_email,
        phone: phone.presence,
        mobile: mobile.presence,
        job_title: job_title.presence,
        domain: account.full_domain
    }
    if !(agent?) && account.login_with_alias?
      alias_params = if @alias_payload.blank?
        user_email_aliases
      else
        @alias_payload[:alias]
      end
      alias_params = alias_params.reject { |alias_entry| alias_entry[:alias_value].blank? }
      freshid_properties[:alias] = alias_params if alias_params.present?
    end
    freshid_properties[:admin] = true if (freshid_v2_silent_migration_in_progress? || account.freshid_v2_sso_migration?) && privilege?(:admin_tasks)
    freshid_properties[:employee] = ::WorkspaceStrategies::Helpers::Agent.fetch('employee_validation', self, account, account_mode: account.mode)
    if account.freshid_org_v2_enabled?
      freshid_properties[:timezone] = time_zone.presence
      freshid_properties[:locale] = ::User::Constants::FRESHID_LANGUAGE_MAPPING_INVERT[language].to_s.presence.nil? ? ::User::Constants::FRESHID_LANGUAGE_MAPPING_INVERT["en"].to_s : ::User::Constants::FRESHID_LANGUAGE_MAPPING_INVERT[language].to_s
    end
    freshid_properties
  end
  # rubocop:enable Rails/DynamicFindBy, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity

  def user_email_aliases
    unless account.account_additional_settings.additional_settings.key?(:alias_label)
      response = ::UserEmail.create_user_alias_label account.organisation.domain, account.organisation.org_uid
      ::UserEmail.add_alias_labels_in_account_additional_settings account, response if response
    end
    email_alias = []
    sec_emails = user_emails.select { |email_obj| !email_obj.primary_role? }
    sec_emails = sec_emails.map(&:email).uniq
    alias_labels_with_id = account.account_additional_settings.additional_settings[:alias_label]
    ::UserEmail::ALIAS_LABELS.each_with_index do |label, index|
      next if sec_emails[index].nil?
      email_alias << { label_name: label, label_id: alias_labels_with_id[label.to_sym], alias_value: sec_emails[index]}
    end
    return email_alias
  end

  def freshid_org_v2_enabled_account?
    account.freshid_org_v2_enabled?
  end

  def update_freshid_user(params = {}, impersonation_info = nil)
    return true if deleted
    return if params.blank?
    uid = freshid_uuid
    return if uid.blank?
    params.each { |k, v| params[k] = v.presence }
    params.deep_symbolize_keys!
    if account.freshid_org_v2_enabled?
      freshid_user = get_fid_user(params[:email], uid)
      uid = freshid_user.id
      params.delete(:email) if params[:email]&.casecmp?(freshid_user&.email.to_s)
      return if freshid_user.blank?
      params[:job_title] = params[:job_title].try(:strip) if params[:job_title].present?
      updatable_freshid_v2_attr = ::User::Constants::FRESHID_USER_ATTRIBUTES_V2 - [:time_zone, :language] + [:timezone, :locale]
      if params[:language].present?
        params[:locale] = ::User::Constants::FRESHID_LANGUAGE_MAPPING_INVERT[params[:language]].nil? ? ::User::Constants::FRESHID_LANGUAGE_MAPPING_INVERT[(Portal.current || Account.current.main_portal_from_cache).language]&.to_s : ::User::Constants::FRESHID_LANGUAGE_MAPPING_INVERT[params[:language]]&.to_s
        params.delete(:language)
      end
      if params[:time_zone].present?
        params[:timezone] = params[:time_zone]
        params.delete(:time_zone)
      end
      if account.login_with_alias? and !(agent?)
        u_emails = params.delete(:u_emails)
        u_emails = [] if u_emails.nil?
        u_emails = u_emails.map(&:downcase)
        aliases = freshid_user.alias.each_with_object({}) { |obj, res| res[obj[:label_name]] = obj[:alias_value] }
        aliases.deep_symbolize_keys!
        aliases.delete :email
        response = handle_swap_and_all_shift_scenerios(params, uid, u_emails, aliases)
        if response[:updated_freshid_user]
          aliases = response[:updated_freshid_user].alias.each_with_object({}) { |obj, res| res[obj[:label_name]] = obj[:alias_value] }
          aliases.deep_symbolize_keys!
          aliases.delete(:email)
          params.delete(:email) if response[:exact_swap_or_shift_primary_to_secondary]
        else
          return response[:updated_freshid_user] if response[:swap_scenerios]
        end
        alias_params = check_and_build_alias_payload(u_emails, aliases)
        params.merge!(alias_params) unless alias_params[:alias].empty?
      end
      attribute_change = false
      updatable_freshid_v2_attr.each do |freshid_attribute|
        if freshid_user.public_send(freshid_attribute) != params[freshid_attribute]
          attribute_change = true
          break
        end
      end
      return freshid_user unless attribute_change
    end
    # passing uuid & id to Handle Freshid V1 and V2.
    # uuid is used by Freshid V1, id by Freshid V2 User model.
    self.class.freshid_user_class.new({ uuid: uid, id: uid }).update(params, nil, false, {}, {}, {}, impersonation_info)
  end

  # rubocop:disable Rails/DynamicFindBy
  def get_fid_user(email, uid)
    old_fid_user = ::Freshid::V2::Models::User.find_by_id(uid)
    fid_user = ::Freshid::V2::Models::User.find_by_email(email) if email.present? && !email&.casecmp?(old_fid_user&.email.to_s)
    return old_fid_user if fid_user.blank? && old_fid_user.present?
    # This below changes are for two scenarios
    # The email id that's changed is already a user present in FID and part of different account.
    # This change was added for the scenario if there is mismatch of user_ids in FID and it creates / maps the user and map to FID.
    destroy_freshid_user(old_fid_user&.email) if old_fid_user&.email.present?
    new_freshid_user = create_freshid_v2_user(nil, fid_user&.email)
    save!
    new_freshid_user
  end
  # rubocop:enable Rails/DynamicFindBy

  def sync_secondary_emails_from_freshid(usr_email, is_update, freshid_user_obj = nil)
    return unless Account.current&.login_with_alias?
    freshid_user = freshid_user_obj || ::Freshid::V2::Models::User.find_by_email(usr_email)
    return if freshid_user.blank? || freshid_user.alias.blank?
    aliases = freshid_user.alias.filter_map do |alias_entry|
      next if alias_entry[:label_name] == "email"

      alias_entry[:alias_value].presence
    end
    existing_sec_emails_hash = user_emails.select { |email_obj| !email_obj.primary_role? }.each_with_object({}) {|obj, res| res[obj.email] = obj}
    existing_sec_emails = existing_sec_emails_hash.keys.uniq
    return unless aliases.difference(existing_sec_emails).any? || existing_sec_emails.difference(aliases).any?
    email_attributes = []
    if is_update
      email_attributes << { 'email' => email, 'id' => primary_email.id, 'primary_role' => true, '_destroy' => false }
      emails_to_be_destroyed = existing_sec_emails.difference(aliases)
      emails_to_be_destroyed.each do |user_email|
        email_attributes << { 'email' => user_email, 'id' => existing_sec_emails_hash[user_email].id, '_destroy' => 1 }
      end
      emails_to_be_added = aliases.difference(existing_sec_emails)
      emails_to_be_added.each do |user_email|
        email_attributes << { 'email' => user_email, 'primary_role' => false }
      end
    else
      self.user_emails = [primary_email]
      email_attributes += aliases.map { |user_eml| { 'email' => user_eml, 'primary_role' => false } }
    end
    return if email_attributes.empty?
    assign_or_update_alias_emails(email_attributes, is_update)
  end

  def active_freshid_user?
    if freshid_org_v2_enabled_account?
      active? && primary_email.verified?
    else
      active? && primary_email.verified? && freshid_enabled_agent?
    end
  end

  def freshid_enabled_agent?
    agent? && freshid_enabled_account?
  end

  def show_freshid_banner?
    if self.privilege?(:admin_tasks)
      defined?(@freshid_banner) ? @freshid_banner : @freshid_banner = BaseRedis.key_exists?(::Redis::RedisKeys.key(:freshid_banner, self.account_id))
      return @freshid_banner unless @freshid_banner
      defined?(@freshid_banner_disabled) ? @freshid_banner_disabled : @freshid_banner_disabled = BaseRedis.key_exists?(::Redis::RedisKeys.multi_key(:freshid_banner_disabled, self.account_id, self.id))
      return !@freshid_banner_disabled
    end
    return false
  end

  def disable_banner
    # use this like user.disable_banner('freshid_banner_disabled')
    # This uses multi_key of BaseRedis
    BaseRedis.set_key(::Redis::RedisKeys.multi_key(:freshid_banner_disabled, self.account_id, self.id), true)
  end

  def valid_freshid_password?(incoming_password)
    return valid_freshid_login?(incoming_password) if freshid_org_v2_enabled_account?
    password_available = password_flag_exists?(email) || false
    valid = password_available && valid_password?(incoming_password)
    unless valid
      remove_password_flag(email, account_id)
      valid = valid_freshid_login?(incoming_password)
      update_with_fid_password(incoming_password) if valid
    end
    valid
  end

  def split_freshid_attributes(params)
    if self.freshid_org_v2_enabled_account?
      params[:freshid_params] = params.extract!(*::User::Constants::MODEL_CHANGES_FRESHID_V2_ATTRIBUTES)
    elsif self.freshid_enabled_agent?
      freshid_params = params.slice(*::Agent::AGENT_FRESHID_FIELDS)
      params.extract!(*::Agent::AGENT_FRESHID_FIELDS)
      params[:freshid_params] = freshid_params
    end
    params
  end

  def organisation_admin?
    return @org_admin if defined?(@org_admin)
    @org_admin = begin
      return false unless freshid_org_v2_enabled_account?
      response = ::Freshid::V2::Models::User.organisation_admins(freshid_uuid)
      response ? response[:status] : false
    end
  end

  def save_freshid_attributes!
    return if freshid_authorization.nil?
    freshid_params = {}
    # filter freshid attributes.
    User::MODEL_CHANGES_FRESHID_V2_ATTRIBUTES.each do |freshid_attribute|
      next if self.changes[freshid_attribute].blank?
      freshid_gem_attribute = freshid_attribute == User.last_name ? :last_name : freshid_attribute
      freshid_gem_attribute = :first_name if freshid_attribute == :name
      freshid_gem_attribute = :timezone if freshid_attribute == :time_zone
      freshid_gem_attribute = :locale if freshid_attribute == :language
      freshid_params[freshid_gem_attribute] = freshid_attribute == :name ? self.first_name.to_s : self.changes[freshid_attribute].last.to_s
    end
    nullify_freshid_attributes_in_model_changes
    # update call to freshid
    self.class.freshid_user_class.new({ id: freshid_uuid }).update(freshid_params) if freshid_params.present?
  end

  def map_workspace_to_freshid(workspace_id)
    org_domain = account.organisation_domain
    product_workspace_ids_to_map_or_unmap = {
      product_workspace_ids_to_map: [workspace_id.to_s],
    }
    self.class.freshid_user_class.new({ id: freshid_uuid }).update({}, org_domain, false, {}, product_workspace_ids_to_map_or_unmap)
  end

  def freshid_uuid
    freshid_user_id || freshid_authorization&.uid
  end

  def notify_uuid_change_to_user!
  end

  def upload_avatar_to_freshid
    upload_image_to_freshid(avatar, freshid_uuid, :user_avatar)
  end

  def restricted_requester_account?
    account.freshid_v2_restricted_requester?
  end

  def user_already_mapped_in_org?(user_email = nil)
    return false if email.blank? && user_email.blank?
    user_email = user_email || email
    response = Freshid::V2::Models::User.is_user_account_mapping_exists(user_email, account.full_domain, account.organisation_domain)
    response&.dig(:status)
  end

  def freshid_v2_create_user?
    (self.class.freshid_v2_silent_migration_in_progress? || (freshid_org_v2_enabled_account? && !account_admin)) && !skip_freshid && !guest_user?
  end

  def freshid_agent_not_org_account_admin?
    freshid_enabled_agent? && !signed_up_admin?
  end

  def update_freshid_user_type
    SidekiqWorker.enqueue(Freshid::V2::UserTypeUpdate, update_user_id: id)
  end

  private

  def assign_or_update_alias_emails(email_attributes, is_update)
    user_email_attr = {}
    user_email_attr[:user_emails_attributes] = Hash[(0...email_attributes.size).zip email_attributes]
    if is_update
      self.update(user_email_attr)
    else
      self.user_emails_attributes = user_email_attr[:user_emails_attributes]
    end
  end

  def handle_swap_and_all_shift_scenerios(params, uid, u_emails, aliases)
      old_pri_email = params[:old_pri_email]
      old_sec_emails = params[:old_sec_emails]
      old_sec_emails = [] if old_sec_emails.nil?
      alias_labels_with_id = account.account_additional_settings.additional_settings[:alias_label]
      swap_scenerios = false
      response = nil
      exact_swap_or_shift_primary_to_secondary = true
      if params[:email] && (params[:verify_email] || (old_sec_emails.include?(params[:email]) && u_emails.include?(old_pri_email)))
        swap_scenerios = true
        response = handle_exact_swap_or_shift_primary_to_secondary(params[:email], alias_labels_with_id, uid, true, aliases)
      elsif params[:email] && u_emails.include?(old_pri_email)
        swap_scenerios = true
        response = self.class.freshid_user_class.new({ uuid: uid, id: uid }).update({email: params[:email]})
      elsif params[:email] && old_sec_emails.include?(params[:email])
        exact_swap_or_shift_primary_to_secondary = false
        swap_scenerios = true
        response = handle_exact_swap_or_shift_primary_to_secondary(params[:email], alias_labels_with_id, uid, false, aliases)
      end
      return { updated_freshid_user: response, swap_scenerios: swap_scenerios, exact_swap_or_shift_primary_to_secondary: exact_swap_or_shift_primary_to_secondary }
  end

  def handle_exact_swap_or_shift_primary_to_secondary(user_email, alias_labels_with_id, uid, exact_swap, aliases)
    key_of_existing_alias = aliases.key(user_email)
    alias_payload = { alias: [{label_id: alias_labels_with_id[key_of_existing_alias], label_name: key_of_existing_alias.to_s, alias_value: ""}] }
    response = self.class.freshid_user_class.new({ uuid: uid, id: uid }).update(alias_payload)
    response = self.class.freshid_user_class.new({ uuid: uid, id: uid }).update({email: user_email}) if response && exact_swap
    response
  end

  def filtered_alias(v2_user, sec_emails)
    new_sec_emails = sec_emails
    if v2_user
      existing_aliases = v2_user.alias.map { |aliases| aliases[:alias_value] unless aliases[:label_name] == "email" }.compact!
      new_sec_emails = sec_emails - existing_aliases
    end
    new_sec_emails
  end

  def build_payload_if_existing_user_in_org(v2_user, sec_emails)
    if v2_user
      existing_aliases = v2_user.alias.each_with_object({}) { |obj, res| res[obj[:label_name]] = obj[:alias_value] }
      existing_aliases.deep_symbolize_keys!
      existing_aliases.delete :email
      @alias_payload = check_and_build_alias_payload sec_emails, existing_aliases
    end
    @alias_payload
  end

  def taken_alias_and_emails(u_emails, freshid_user, is_update)
    not_error = true
    already_taken_emails, already_taken_alias = [], []
    u_emails.each do |user_email|
      response = ::Freshid::V2::Models::User.find_by_alias(user_email)
      if response && ((is_update && !(freshid_user&.id == response.id)) || (!is_update))
        if response.email == user_email
          already_taken_emails << user_email
        else
          already_taken_alias << user_email
        end
        not_error = false
      end
    end
    return { not_error: not_error, already_taken_emails: already_taken_emails, already_taken_alias: already_taken_alias }
  end

  def check_and_build_alias_payload(u_emails, aliases)
    u_emails = [] if u_emails.nil?
    u_alias, new_labels, not_used_lables = [], [], []
    check_and_create_alias_labels
    alias_labels_with_id = account.account_additional_settings.additional_settings[:alias_label]
    new_emails = u_emails - aliases.values
    fid_alias_values = aliases.values
    fid_alias_labels = aliases.keys
    fid_alias_values.each do |user_email|
      # In this block we are taking the alias labels which are available to use(Not used alias) for this user.
      next if u_emails.include?(user_email)
      new_labels << aliases.key(user_email)
    end
    if new_labels.length >= new_emails.length
      new_labels.each_with_index do |label, index|
        if new_emails[index].nil?
          not_used_lables << label
          next
        end
        u_alias << {label_id: alias_labels_with_id[label], label_name: label.to_s, alias_value: new_emails[index]}
      end
      not_used_lables.each do |label|
        u_alias << {label_id: alias_labels_with_id[label], label_name: label.to_s, alias_value: ""}
      end
    else
      default_labels = (::UserEmail::ALIAS_LABELS).map &:to_sym
      labels_to_added = default_labels - fid_alias_labels
      new_labels += labels_to_added
      new_labels.each_with_index do |label, index|
        next if new_emails[index].nil?
        u_alias << {label_id: alias_labels_with_id[label], label_name: label.to_s, alias_value: new_emails[index]}
      end
    end
    { alias: u_alias }
  end

  def destroy_freshid_user_condition?
    (((email_changed? && email.nil?) || forgot?) && !deleted?) || deactivating_contact? || deactivating_agent?
  end

  def nullify_freshid_attributes_in_model_changes
    # Handling the name attribute separately
    restore_attributes(::User::MODEL_CHANGES_FRESHID_V2_ATTRIBUTES.reject { |attribute| attribute == :name })
    self.first_name = name_was if name_changed?
  end

  def check_for_empty_freshid_fields
    return if deleted? || skip_freshid || user_already_mapped_in_org?
    fid_user = ::Freshid::V2::Models::User.find_by_email(email)
    errors.add(:multiple, I18n.t('user.errors.freshid_field_update_v2')) if fid_user.present? && fid_user.first_name.blank?
  end

  # remove If block - FRESHID V1 DEPRECATE
  def check_for_freshid_fields
    return if account.freshid_org_v2_enabled? || deleted? || skip_freshid
    if account.freshid_enabled?
      # v1
      if !email_changed? && !freshid
        unallowed_fields = (::Agent::AGENT_FRESHID_FIELDS.collect(&:to_s) & changes.keys)
        freshid_v1_fields_updated = unallowed_fields.any? && unallowed_fields.any? { |field| changes[field].any?(&:present?) }
        errors.add(:multiple, I18n.t("user.errors.freshid_field_update")) if freshid_v1_fields_updated
      end
    end
  end

  def backup_freshid_uuid
    @uuid = freshid_authorization&.uid
  end

  def relink_freshid_agent
    destroy_freshid_user
    create_freshid_user
  end

  # remove freshid_enabled_agent? check - FRESHID V1 DEPRECATE
  def freshid_user_exists?
    freshid_enabled_agent? || (has_email? && freshid_org_v2_enabled_account?)
  end

  def relink_freshid_user
    return if email.nil?
    destroy_freshid_user
    create_freshid_v2_user
  end

  def freshid_v1_agent_or_freshid_v2_enabled?
    freshid_enabled_agent? || freshid_org_v2_enabled_account?
  end

  def freshid_integration_enabled_account?
    freshid_enabled_account? || freshid_org_v2_enabled_account?
  end

  def freshid_enabled_and_agent?
    agent? && account.freshid_integration_enabled?
  end

  def freshid_disabled_or_customer?
    !freshid_enabled_and_agent?
  end

  # Check whether to create FreshID User on Account SignUp
  def signed_up_admin?
    account.admin_email == email && account.org_create
  end

  def valid_freshid_login?(incoming_password)
    login_credentials = {
        email: email,
        password: incoming_password
    }
    freshid_login = account.freshid_org_v2_enabled? ? Freshid::V2::Login.new(login_credentials) : Freshid::Login.new(login_credentials)
    freshid_login.authenticate_user
    freshid_login.valid_credentials?
  end

  def set_random_password
    self.password = SecureRandom.hex
    update_columns(crypted_password: crypted_password, password_salt: password_salt)
  end

  def update_with_fid_password(fid_password)
    self.password = fid_password
    update_columns(crypted_password: crypted_password, password_salt: password_salt)
    set_password_flag(email)
  end

  def freshid_split_names
    [first_name, nil, last_name]
  end

  def assign_freshid_attributes_to_user freshid_user
    self.first_name = freshid_user.first_name
    self.last_name = freshid_user.last_name
    self.phone = freshid_user.phone
    self.mobile = freshid_user.mobile
    self.job_title = freshid_user.job_title
    self.active = primary_email.verified = freshid_user.active? unless Thread.current[:reverse_sync] || Thread.current[:is_freshservice_support_agent_create_flow]
    self.password_salt = self.crypted_password = nil
    return unless account.freshid_org_v2_enabled?
    sync_secondary_emails_from_freshid(freshid_user.email, false, freshid_user) unless agent? || system_user?
    self.email = freshid_user.email
    self.language = ::User::Constants::FRESHID_LANGUAGE_MAPPING[freshid_user.locale&.to_sym].presence if language != ::Language::ALPHA_LANGUAGE # if user created with alpha language, don't sync it again from freshid attributes.
    self.time_zone = freshid_user.timezone
  end

  def freshid_enabled_account?
    account.freshid_enabled?
  end
  end
end
