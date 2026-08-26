module Freshid::V2::MigrationHelper
  LOCAL_FOLDER_PATH = '/tmp'
  UPDATE_MASK = ['modules.enabled', 'modules.entrypoint_id']

  def upload_image_to_freshid(attachment, user_uuid, image_type, entrypoint_id = nil)
    return if attachment.nil? || (!attachment.image? && !gif?(attachment.content_file_name))
    local_file_name = generate_filename(attachment.content_file_name)
    FileUtils.mkdir_p "#{LOCAL_FOLDER_PATH}/#{Account.current.id}"
    local_file_path = "#{LOCAL_FOLDER_PATH}/#{Account.current.id}/#{local_file_name}"
    attachment.content.copy_to_local_file(nil, local_file_path)
    resized_image_file_path = resize_image(local_file_name, image_type)
    image_data = Base64.strict_encode64(File.read(resized_image_file_path))
    FileUtils.rm_rf "#{LOCAL_FOLDER_PATH}/#{Account.current.id}"
    upload_image_to_org(Account.current.organisation, user_uuid, image_type, image_data, entrypoint_id)
  end

  def perform_freshid_v2_migration(account, sso_migration = false, migrate_sso = false)
    begin
      # reset current as access token of current user is used instead of client token and
      # its throwing error as authorization of current user is not yet saved.
      current_user = User.current
      User.reset_current
      main_portal = account.main_portal
      migrate_users_and_enable_feature(account, sso_migration, migrate_sso)
      migrate_account_and_user_images(account)
      update_cname_to_fid(account, main_portal.portal_url) if main_portal&.portal_url.present?
      portals = account.portals.exclude_main_portal
      migrate_portal_and_portal_images(account, portals) unless portals.empty?
    ensure
      # disable SSO flag on succesful migration and check for v1 key in the end_of migration
      main_portal.update(sso_enabled: false) if main_portal.sso_enabled?
      account.remove_freshid_key if account.freshid_key_exists? && !account.multi_account_msp_enabled?
      clear_portals_cache(account, portals)
      current_user&.make_current
    end
  end

  def update_cname_to_fid(account, portal_url)
    begin
      v2_params = { domain: account.full_domain, name: account.name, url: "https://#{portal_url}/support/login" }
      freshid_account = Freshid::V2::Models::Account.new({ domain: account.full_domain })
      response = freshid_account.update(v2_params, account.organisation_domain)
      Rails.logger.info "FRESH ID V2 ACCOUNT CNAME UPDATE :: Args: #{portal_url.inspect} :: Response: #{response.inspect}"
    rescue => e
      @migration_errors << [account.id, e.message, e.backtrace]
    end
  end

  def clear_portals_cache(account, portals)
    begin
      key = MemcacheKeys.key(:account_main_portal, account.id)
      MemcacheKeys.delete_from_cache key
      account.remove_instance_variable(:@main_portal_cache) if account.instance_variable_defined?(:@main_portal_cache)
      account.clear_account_additional_settings_from_cache
      account.clear_organisation_from_cache
      return if portals.empty?
      portals.each do |portal|
        key = MemcacheKeys.key(:portal_by_url, portal.portal_url)
        MemcacheKeys.delete_from_cache key
      end
    rescue => e
      @migration_errors << [account.id, e.message, e.backtrace]
    end
  end

  def set_password_for_user(org_domain, user)
    return if user.crypted_password.blank?
    url = "https://#{org_domain}/api/v2/users/#{user.freshid_uuid}/passwords"
    token = generate_client_credential_token(org_domain)
    params = {
      password_hash: generate_password_hash(user)
    }
    response = HTTParty.post(url, {
      body: params.to_json,
      headers: {
        'Authorization' => "Bearer #{token}",
        'Content-type' => 'application/json'
      }
    })
    log("Response while setting password - #{response.inspect}")
  end

  def migrate_user_and_password(user, org_domain, sso_migration = false)
    freshid_user = create_or_update_freshid_user(user, org_domain, sso_migration)
    log("The find/create user response - #{freshid_user.inspect}")
    return if freshid_user.blank?
    if sso_migration
      @sample_freshid_uuid = freshid_user.id
      send_activation_email(user.account, user.email) unless user.account.is_sandbox?
    else
      create_or_update_user_authorization(user, freshid_user.id)
      sync_freshid_attributes_to_user(user, freshid_user)
      user.update_columns(freshid_user_id: freshid_user.id)
      user.reload
      set_password_for_user(org_domain, user) unless @sandbox_create || Thread.current[:account_clone]
    end
    freshid_user
  end

  private

  def create_or_update_freshid_user(user, org_domain, sso_migration = false)
    freshid_user = nil
    user_already_mapped = user.send(:user_already_mapped_in_org?)
    if user_already_mapped
      freshid_user = Freshid::V2::Models::User.find_by_email(user.email)
      if !sso_migration && freshid_user.status == :INACTIVE && user.crypted_password.present?
        user_account_params = {account_identifier: @freshid_account_id.to_s, show_in_omnibar: false}
        freshid_params = {}
        freshid_params[:status] = 'ACTIVATED'
        freshid_params[:timezone] = user.time_zone
        freshid_params[:locale] = User::FRESHID_LANGUAGE_MAPPING_INVERT[user.language].to_s.presence.nil? ? User::FRESHID_LANGUAGE_MAPPING_INVERT['en'].to_s : User::FRESHID_LANGUAGE_MAPPING_INVERT[user.language].to_s
        freshid_user = Freshid::V2::Models::User.new(id: freshid_user.id).update(freshid_params, nil, false, user_account_params)
      end
    else
      freshid_params = user.freshid_attributes
      freshid_params[:timezone] = user.time_zone.presence
      freshid_params[:locale] = User::FRESHID_LANGUAGE_MAPPING_INVERT[user.language].to_s.presence.nil? ? User::FRESHID_LANGUAGE_MAPPING_INVERT['en'].to_s : User::FRESHID_LANGUAGE_MAPPING_INVERT[user.language].to_s
      freshid_params[:status] = get_user_status(user) unless sso_migration
      freshid_params[:admin] = true if user.privilege?(:admin_tasks)
      user_account_params = {account_identifier: @freshid_account_id.to_s, show_in_omnibar: false}
      freshid_user = Freshid::V2::Models::User.create(freshid_params, org_domain, user_account_params)
    end
    freshid_user
  end

  def sync_freshid_attributes_to_user(user, freshid_user)
    user.first_name = freshid_user.first_name
    user.last_name = freshid_user.last_name
    user.phone = freshid_user.phone
    user.mobile = freshid_user.mobile
    user.job_title = freshid_user.job_title
    user.language = User::FRESHID_LANGUAGE_MAPPING[freshid_user.locale.to_sym].presence
    user.time_zone = freshid_user.timezone
  end

  def send_activation_email(account, user_email)
    org_domain = account.organisation_domain
    query_params = { redirect_uri: "https://#{org_domain}/security" }
    token = Freshid::V2::Auth.refresh_client_access_token(org_domain).try(:credentials).access_token
    HTTParty.patch("https://#{org_domain}/api/v2/users/#{user_email}/resend", headers: { 'Authorization' => "Bearer #{token}" }, body: query_params.to_json)
  end

  def migrate_account_and_user_images(account)
    @migration_errors = []
    migrate_account_logo_and_fav_icon(account) unless account.is_sandbox?
    migrate_user_profile_images(account)
    return if @migration_errors.empty?
    mail_body = "Profile Image Migration Errors \n"
    mail_body << @migration_errors.map { |migration_error| migration_error.join("\n") }.join("\n")
    send_mail(body: mail_body, subject: "Profile Image Errors for account - #{account.full_domain}")
  end

  def migrate_users_and_enable_feature(account, sso_migration = false, migrate_sso = false)
    @migration_errors = []
    set_migration_key(account)
    block_org_transfer(account) if account.multi_account_msp_enabled?
    migrate_users(account, sso_migration)
    delete_users_password_policy(account)
    perform_email_notification_changes(account)
    remove_deactivated_agents_in_org(account) if account.freshid_enabled?
    if !account.multi_account_msp_enabled?
      cancel_active_sessions(account) if migrate_sso
    elsif account.multi_account_msp_enabled? && !account.freshid_v2_sso_migration? && org_accounts_migrated?(account)
      mig_cleanup_for_multi_account_msp(account, migrate_sso)
    end
    disable_migration_key_and_enable_feature(account)
    send_migration_complete_email(account)
  end

  def mig_cleanup_for_multi_account_msp(account, migrate_sso = false)
    org_accounts = account.organisation.org_accounts
    org_accounts.each do |org_account|
      account_id = org_account.account_id
      Sharding.select_shard_of(account_id) do
        begin
          msp_org_account = Account.fetch_by_id(account_id).make_current
          disable_migration_key_and_enable_feature(msp_org_account)
          cancel_active_sessions(msp_org_account) if migrate_sso
        ensure
          Account.reset_current_account
        end
      end
    end
    account.make_current
  end

  def org_accounts_migrated?(account)
    org_accounts_migrated = true
    org_accounts = account.organisation.org_accounts
    org_accounts.each do |org_account|
      account_id = org_account.account_id
      Sharding.select_shard_of(account_id) do
        msp_org_account = Account.fetch_by_id(account_id).make_current
        org_accounts_migrated = false unless msp_org_account.freshid_v2_restricted_requester?
      end
    end
    account.make_current
    org_accounts_migrated
  end

  def block_org_transfer(account)
    Freshid::V2::Models::Account.new(domain: account.full_domain).update({account_transfer_enabled: false}, account.organisation_domain)
  end

  def send_migration_complete_email(account)
    mail_body = "Account - #{account.full_domain} has been migrated successfully to Freshid V2.\n"
    mail_subject = 'Account Migrated to Freshid V2'
    if @migration_errors.present?
      mail_body << "Migration Errors \n"
      mail_body << @migration_errors.map { |migration_error| migration_error.join("\n") }.join("\n")
      mail_subject << ' - With Errors'
    end
    send_mail(body: mail_body, subject: mail_subject)
  end

  def migrate_portal_and_portal_images(account, portals)
    org_domain = account.organisation.domain
    portals.each do |portal|
      unless portal.preferences[:migration_status].nil?
        portal.preferences&.delete(:migration_status)
        portal.sso_enabled = false
        portal.save!
      else
        @migration_errors = []
        entrypoint_info = create_entrypoint(account, portal, org_domain)
        response = create_portal_association(account, portal, entrypoint_info, org_domain) unless entrypoint_info.nil?
        entrypoint_info.destroy if response.nil? && !entrypoint_info.nil?
        unless @migration_errors.empty?
          mail_body = "Sub portals Migration Errors \n"
          mail_body << @migration_errors.map { |migration_error| migration_error.join("\n") }.join("\n")
          send_mail(body: mail_body, subject: "Sub portals Migration Errors - #{account.full_domain} - #{portal.portal_url}")
        end
      end
    end
  end

  def create_entrypoint(account, portal, org_domain)
    begin
      portal_url = portal.portal_url
      slug = rand(Time.new.strftime('%s%3N').to_i)
      response = Freshid::V2::Models::Entrypoint.create({"title": portal.name, "slug": slug.to_s}, org_domain)
      raise("Error while creating entrypoint for portal #{portal_url} in freshid migration") unless response
      response
    rescue => e
      @migration_errors << [account.id, e.message, e.backtrace]
      response
    end
  end

  # rubocop:disable Metrics/AbcSize
  def create_portal_association(account, portal, entrypoint_info, org_domain)
    if account.multi_account_msp_enabled?
      @freshid_account_id = (account.get_freshid_v2_account_id || account.freshid_v2_sso_migration_details[:freshid_account_id])
    else
      @freshid_account_id ||= account.freshid_account_id
    end
    request_parameters = { 'account_id': @freshid_account_id, 'name': portal.name, 'url':"#{portal.url_protocol}://#{portal.portal_url}" }
    begin
      portal_info = Freshid::V2::Models::Portal.create(request_parameters, org_domain)
      raise("Error while calling freshid api to create portal records for #{portal.portal_url} in freshid migration") if portal_info.nil?
      mapping_response = map_portals_and_password_policies(account, portal, portal_info, entrypoint_info, org_domain)
      unless mapping_response.nil?
        portal.update_column(:preferences, portal.preferences.merge({freshid_portal: {portal_id: portal_info.id}}))
        portal.clear_portal_specific_cache(portal.main_portal, portal.account, portal.portal_url)
        migrate_portal_logo(account, entrypoint_info.entrypoint_id, portal.logo, portal)
      end
      mapping_response
    rescue => e
      @migration_errors << [account.id, e.message, e.backtrace]
      mapping_response
    end
  end
  # rubocop:enable Metrics/AbcSize

  def map_portals_and_password_policies(account, portal, portal_info, entrypoint_info, org_domain, modules = [])
    begin
      entrypoint_mapping = Freshid::V2::Models::Entrypoint.find_by_id(entrypoint_info.entrypoint_id, org_domain)
      raise("Error while fetching created entrypoint during freshid migration for portal #{portal.portal_url}") unless entrypoint_mapping
      entrypoint_mapping.modules.each do |auth_module|
        enabled = ((auth_module[:type] == 'GOOGLE') ? account.features_included?(:google_signin) : true)
        modules << {id: auth_module[:id], enabled: enabled, entrypoint_id: auth_module[:entrypoint_id]}
      end
      response = Freshid::V2::Models::Entrypoint.new.update(build_entrypoint_info(entrypoint_info, modules, portal_info), org_domain)
      raise("Error while mapping portal and entrypoint in freshid migration for portal #{portal.portal_url}") unless response
      response
    rescue => e
      @migration_errors << [account.id, e.message, e.backtrace]
      response
    end
  end

  def migrate_portal_logo(account, entrypoint_id, logo, portal)
    return unless logo
    begin
      @sample_freshid_uuid ||= account.authorizations.where(provider: 'freshid').where.not(uid: nil).limit(1).pluck(:uid)[0]
      response = upload_image_to_freshid(logo, @sample_freshid_uuid, :entry_point_logo, entrypoint_id)
      raise("Error while uploading portal logo in freshid migration for portal #{portal.portal_url}") unless response
      response
    rescue => e
      @migration_errors << [account.id, e.message, e.backtrace]
    end
  end

  def build_entrypoint_info(entrypoint_info, modules, portal_info)
    {entrypoint_id: entrypoint_info.entrypoint_id,
     title: entrypoint_info.title,
     slug: entrypoint_info.slug,
     portal_ids: [portal_info.id],
     user_type: 'AGENT',
     modules: modules,
     update_mask: UPDATE_MASK}
  end

  def generate_filename(original_filename)
    filename_split = original_filename.split('.')
    file_extension = filename_split.pop
    filename_without_extension = filename_split.join
    filename_without_extension =~ /(\W)/
    return original_filename if $1.nil?
    new_filename = filename_without_extension.gsub!(/\W/, '')
    new_filename = (0...50).map { ('a'..'z').to_a[rand(26)] }.join if new_filename.blank?
    "#{new_filename}.#{file_extension}"
  end

  def perform_email_notification_changes(account)
    update_password_reset_email_notification(account)
    add_user_invitation_email_notification(account)
  end

  def delete_users_password_policy(account)
    account.contact_password_policy&.destroy
    account.agent_password_policy&.destroy
  end

  def add_user_invitation_email_notification(account)
    user_invitation_email_notification = account.email_notifications.find_by(notification_type: EmailNotification::USER_INVITATION_FRESHID)
    if user_invitation_email_notification.blank?
      account.email_notifications.create!(
          notification_type: EmailNotification::USER_INVITATION_FRESHID,
          agent_notification: true,
          agent_template: Itil::EmailNotificationConstants::AGENT_INVITE_NOTIFICATION[:agent_template],
          agent_subject_template: Itil::EmailNotificationConstants::AGENT_INVITE_NOTIFICATION[:agent_subject_template],
          requester_notification: true,
          requester_template: Itil::EmailNotificationConstants::REQUESTER_INVITE_NOTIFICATION[:requester_template],
          requester_subject_template: Itil::EmailNotificationConstants::REQUESTER_INVITE_NOTIFICATION[:requester_subject_template]
      )
    else
      user_invitation_email_notification.update(
        requester_notification: true,
          requester_template: Itil::EmailNotificationConstants::REQUESTER_INVITE_NOTIFICATION[:requester_template],
          requester_subject_template: Itil::EmailNotificationConstants::REQUESTER_INVITE_NOTIFICATION[:requester_subject_template]
      )
    end
  end

  def update_password_reset_email_notification(account)
    password_reset_email_notification = account.email_notifications.find_by(notification_type: EmailNotification::PASSWORD_RESET)
    password_reset_email_notification&.update!(agent_notification: false, requester_notification: false)
  end

  def send_mail(args = {})
    CustomMailer.post({
      to: ['vamsi.krishna@freshworks.com', 'harini.selvavaidhyanathan@freshworks.com', 'lavanya.alagarswamy@freshworks.com', 'preetha.dhanasekar@freshworks.com',
        'pritha.mohan@freshworks.com', 'niranjanan.harimohan@freshworks.com', 'mansi.sheth@freshworks.com'],
      from: 'vamsi.krishna@freshworks.com',
      cc: '',
      subject: args[:subject],
      content: args[:body]
    }).deliver_custom
  end

  def set_migration_key(account)
    @freshid_account_id = account.freshid_account_id unless account.freshid_v2_sso_migration?
    account.set_freshid_v2_account_id(account.freshid_account_id) if account.multi_account_msp_enabled? && !account.freshid_v2_sso_migration?
    account.update_attribute(:freshid_account_id, nil)
    BaseRedis.set_key(Redis::RedisKeys.key(:freshid_v2_migration, account.id), true)
    enable_fidv2_related_flag(account, :freshid_v2_restricted_requester)
    enable_fidv2_related_flag(account, :freshid_phase3)
  end

  def migrate_users(account, sso_migration = false)
    org_domain = account.organisation.domain
    filter_migration_users(account, sso_migration: sso_migration) do |user|
      next if user.email.blank?
      freshid_user = migrate_user_and_password(user, org_domain, sso_migration)
      @sample_freshid_uuid ||= freshid_user&.id
    end
    update_language_and_tz_for_agents(account) unless account.freshid_v2_sso_migration?
  end

  def update_language_and_tz_for_agents(account)
    account.all_users.where(helpdesk_agent: true, deleted: 0).find_each(batch_size: 50) do |user|
      begin
        user_already_mapped = user.send(:user_already_mapped_in_org?)
        if user_already_mapped
          freshid_user = Freshid::V2::Models::User.find_by_email(user.email)
          freshid_params = {}
          freshid_params[:timezone] = user.time_zone
          freshid_params[:locale] = User::FRESHID_LANGUAGE_MAPPING_INVERT[user.language].to_s.presence.nil? ? User::FRESHID_LANGUAGE_MAPPING_INVERT['en'].to_s : User::FRESHID_LANGUAGE_MAPPING_INVERT[user.language].to_s
          Freshid::V2::Models::User.new(id: freshid_user.id).update(freshid_params)
        end
      rescue => e
        @migration_errors << [user.id, e.message, e.backtrace]
      end
    end
  end

  def migrate_account_logo_and_fav_icon(account)
    @sample_freshid_uuid ||= account.authorizations.where(provider: 'freshid').where.not(uid: nil).limit(1).pluck(:uid)[0]
    begin
      account.upload_logo_to_freshid(@sample_freshid_uuid)
      account.upload_fav_icon_to_freshid(@sample_freshid_uuid)
    rescue => e
      @migration_errors << [account.id, e.message, e.backtrace]
    end
  end

  def disable_migration_key_and_enable_feature(account)
    BaseRedis.remove_key(Redis::RedisKeys.key(:freshid_v2_migration, account.id))
    account.remove_freshid_key if account.freshid_key_exists?
    @freshid_account_id = (account.get_freshid_v2_account_id || account.freshid_v2_sso_migration_details[:freshid_account_id]) if account.multi_account_msp_enabled?
    remove_fidv2_related_flag(account, 'freshid_v2_sso_migration')
    account.update_attribute(:freshid_account_id, @freshid_account_id)
  end

  def migrate_user_profile_images(account)
    filter_migration_users(account, image_migration: true) do |user|
      user.upload_avatar_to_freshid
    end
  end

  def generate_password_hash(user)
    "#{user.password_salt};#{user.crypted_password}"
  end

  def filter_migration_users(account, options = {})
    where_clause = 'deleted=0'
    requesters_only = (!options[:sso_migration] && account.freshid_enabled? && !options[:image_migration])
    where_clause += ' AND helpdesk_agent=0' if requesters_only && !account.freshid_v2_sso_migration?
    account.all_users.where(where_clause).find_each(batch_size: 50) do |user|
      begin
        yield(user)
      rescue => e
        @migration_errors << [user.id, e.message, e.backtrace]
      end
    end
  end

  def create_or_update_user_authorization(user, new_uuid)
    if user.freshid_authorization.nil?
      user.authorizations.create!({
        provider: 'freshid',
        uid: new_uuid
      })
    else
      user.freshid_authorization.uid = new_uuid
      user.freshid_authorization.refresh_token = user.freshid_authorization.access_token = nil
      user.freshid_authorization.save!
    end
  end

  def get_user_status(user)
    user.active? ? 'ACTIVATED' : 'INACTIVE'
  end

  def upload_image_to_org(organisation, user_uuid, image_type, image_data, entrypoint_id = nil)
    if entrypoint_id.present?
      response = Freshid::V2::Models::Entrypoint.create_entrypoint_image(entrypoint_id, image_data, user_uuid, organisation.domain)
      log("The response after portal logo upload is - #{response.inspect}")
      response
    else
      url = (image_type == :user_avatar) ? "https://#{organisation.domain}/api/v2/images/migrate" : "https://#{organisation.domain}/api/v2/organisation/-/images"
      token = generate_client_credential_token(organisation.domain)
      params = {
          user_identifier: {
              id: user_uuid
          },
          image: image_data
      }
      params[:entity_type] = "ORG_#{image_type.upcase}" unless image_type == :user_avatar
      log("Params before image upload call - user uuid - #{params[:user_identifier].inspect} - entity type - #{params[:entity_type].inspect}")
      response = HTTParty.post(url, {
          body: params.to_json,
          headers: {
              'Authorization' => "Bearer #{token}",
              'Content-type' => 'application/json'
          }
      })
      log("The response after image upload is - #{response.inspect}")
    end
  end

  def generate_client_credential_token(org_domain)
    credentials = Freshid::V2::Auth.refresh_client_access_token(org_domain).try(:credentials)
    credentials.access_token
  end

  def resize_image(file_name, image_type)
    is_png_file = png?(file_name)
    file_name = convert_to_png(file_name) unless is_png_file
    width, height = get_image_dimensions(file_name)
    new_width, new_height = get_resize_dimension_by_image_type(width, height, image_type)
    log("resized image width - #{new_width}")
    log("resized image height - #{new_height}")
    resized_file_path = resize_to_dimension(file_name, new_width, new_height)
    resized_file_path
  end

  def get_resize_dimension_by_image_type(width, height, image_type)
    new_width = 0
    new_height = 0
    # Aspect Ratio is 1:1
    if image_type == :favicon || image_type == :user_avatar
      return [width, height] if width == height
      base_size = (width > height) ? height : width
      new_width = new_height = base_size
    end
    # Aspect Ratio is 4:1
    if image_type == :logo || image_type == :entry_point_logo
      return [width, height] if width == (height * 4)
      base_size = ((width == height) || (width < height)) ? width : height
      new_width = base_size * 4
      new_height = base_size
    end
    [new_width, new_height]
  end

  def get_image_dimensions(file_name)
    stdout, stderr, status = Open3.capture3("identify -format '%wx%h' #{LOCAL_FOLDER_PATH}/#{Account.current.id}/#{file_name}")
    raise "Error while getting image dimensions for image - #{file_name}, STDERR - #{stderr}" unless status.success?
    stdout.strip.split(/x/).map(&:to_i)
  end

  def convert_to_png(file_name)
    file_split_by_dot = file_name.split('.')
    # remove extension
    file_split_by_dot.pop
    file_name_without_extension = file_split_by_dot.join('.')
    new_file_name = "#{file_name_without_extension}.png"
    status = system("convert #{LOCAL_FOLDER_PATH}/#{Account.current.id}/#{file_name} #{LOCAL_FOLDER_PATH}/#{Account.current.id}/#{new_file_name}")
    new_file_name = "#{file_name_without_extension}-0.png" if gif?(file_name)
    status ? new_file_name : raise("Error while converting file to PNG - #{file_name}")
  end

  def png?(file_name)
    file_name.split('.').pop.to_s.eql?('png')
  end

  def gif?(file_name)
    file_name.split('.').pop.to_s.eql?('gif')
  end

  def resize_to_dimension(file_name, new_width, new_height)
    resized_image_path = "#{LOCAL_FOLDER_PATH}/#{Account.current.id}/resized-#{file_name}"
    status = system("convert #{LOCAL_FOLDER_PATH}/#{Account.current.id}/#{file_name} -resize #{new_width}x#{new_height} -gravity center -background transparent -extent #{new_width}x#{new_height} #{resized_image_path}")
    status ? resized_image_path : raise("Error while resizing the image - #{file_name}")
  end

  def log(msg)
    puts msg
    Rails.logger.info msg
  end

  def remove_deactivated_agents_in_org(account)
    account.all_deactivated_agents.find_each(batch_size: 20) do |agent|
      begin
        user = agent.user
        freshid_user = Freshid::V2::Models::User.find_by_email(user.email)
        if freshid_user
          freshid_user.domain = account.full_domain
          freshid_user.destroy
        end
        user.freshid_authorization&.destroy
        if user.freshid_user_id
          user.update_columns(freshid_user_id: nil)
        end
      rescue => e
        log("Error while removing freshid user for email - #{user.email} \n Message - #{e.message}")
      end
    end
  end

  def enable_fidv2_related_flag(account, flag_name)
    flags = account.account_additional_settings.flags || {}
    flags[flag_name] = true
    account.account_additional_settings.update_attribute(:flags, flags)
    account.reload
  end

  def remove_fidv2_related_flag(account, flag_name)
    flags = account.account_additional_settings.flags || {}
    flags.delete(flag_name)
    account.account_additional_settings.update_attribute(:flags, flags)
    account.reload
  end

  def cancel_active_sessions(account)
    account.users.find_each(batch_size: 100) do |user|
      user.reset_persistence_token!
    end
  end
end
