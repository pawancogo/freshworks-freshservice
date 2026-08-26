class Portal
  module FreshidMethods
    extend ActiveSupport::Concern

    include ::Freshid::ControllerMethods

    def freshid_phase3_check?
      # We need to send default portal as well to Fid for new msp.
      WorkspaceStrategies::Helpers::Portal.fetch('sync_portal_to_fid', main_portal, account, skip_sync, account_mode: account.mode)
    end

    def sync_main_portal_to_fid
      body = { 'account_id': (account.freshid_v2_sso_migration? ? account.freshid_v2_sso_migration_details[:freshid_account_id] : account.freshid_account_id) }
      body['name'] = name
      body['url'] = "#{url_protocol}://#{account.full_domain}"
      add_user_mapping_type(body)
      response = Freshid::V2::Models::Portal.create(body, account.organisation_domain)
      return unless response

      preferences[:freshid_portal] ||= {}
      preferences[:freshid_portal][:portal_id] = response.id
      save!
    end

    def update_main_portal_domain_change_to_fid
      return if preferences.dig(:freshid_portal, :portal_id).blank?
      body = { 'account_id': (account.freshid_v2_sso_migration? ? account.freshid_v2_sso_migration_details[:freshid_account_id] : account.freshid_account_id) }
      body['id'] = preferences[:freshid_portal][:portal_id]
      body['url'] = "#{url_protocol}://#{account.full_domain}"
      response = Freshid::V2::Models::Portal.new.update(body)
      raise ActiveRecord::Rollback, "Error while calling freshid api to update portal records in freshid" unless response
      response
    end

    def update_main_portal_to_fid
      # Todo: Handle cname change for main portal
      return unless saved_change_to_name? || login_config_changed_recently?
      return if preferences.dig(:freshid_portal, :portal_id).blank?

      body = { 'account_id': (account.freshid_v2_sso_migration? ? account.freshid_v2_sso_migration_details[:freshid_account_id] : account.freshid_account_id) }
      body['id'] = preferences[:freshid_portal][:portal_id]
      body['name'] = name
      add_user_mapping_type(body)
      response = Freshid::V2::Models::Portal.new.update(body)
      raise ActiveRecord::Rollback, "Error while calling freshid api to update portal records in freshid" unless response
      response
    end

    def update_freshid_portal
      Rails.logger.info "update_freshid_portal start"
      action = transaction_include_any_action?([:update]) ? 'update' : 'create'
      if main_portal? && action.eql?('update')
        update_main_portal_to_fid
        return
      end
      Rails.logger.info "update_freshid_portal start : #{action}"

      response = freshid_portal_api(action)

      raise ActiveRecord::Rollback, "Error while calling freshid api to #{action} portal records in freshid" unless response
      update_column(:preferences, preferences.merge({freshid_portal: {portal_id: response.id}})) if action.eql? 'create'
    end

    def delete_portal_updates
      raise ActiveRecord::Rollback, "Error while calling freshid api to delete portal records in freshid" unless freshid_portal_api('destroy')
    end

    def freshid_portal_api(action)
      org_domain = account.organisation_domain
      Rails.logger.info "update_freshid_portal start freshid_portal_api: #{action}"
      response = case action
      when 'update_workspace_mapping' then Freshid::V2::Models::Portal.new.update workspace_mapping(request_parameters)
      when 'create' then Freshid::V2::Models::Portal.create(request_parameters, org_domain)
      when 'update' then Freshid::V2::Models::Portal.new.update request_parameters
      when 'destroy' then Freshid::V2::Models::Portal.new({ id: preferences.dig(:freshid_portal, :portal_id), account_id: account.freshid_account_id, org_domain: org_domain}).destroy
      end
      if response
        return response
      end
      false
    end

    def request_parameters
      body = { 'account_id': (account.freshid_v2_sso_migration? ? account.freshid_v2_sso_migration_details[:freshid_account_id] : account.freshid_account_id) }
      body['id'] = preferences[:freshid_portal][:portal_id] if preferences[:freshid_portal]
      body['name'] = name if saved_change_to_name?
      body['url'] = "#{url_protocol}://#{portal_url}" if saved_change_to_portal_url? || saved_change_to_ssl_enabled?
      add_user_mapping_type(body)
      add_workspace_details(body)
      Rails.logger.info("portal sync request_parameters: #{body.inspect}")
      body
    end

    def workspace_mapping(body)
      body_copy = body.clone
      body_copy.delete('name')
      body_copy.delete('url')
      body_copy.delete('user_portal_mapping_type')
      body_copy
    end

    def add_workspace_details(body)
      WorkspaceStrategies::Helpers::Portal.fetch('portal_workspace_mapping', body, map_product_workspace_ids, unmap_product_workspace_ids)
    end

    def add_user_mapping_type(body)
      WorkspaceStrategies::Helpers::Portal.fetch('add_user_mapping_type', body, login_config)
    end

    def update_entrypoint_details(id , name, url)
      begin
        preferences[:freshid_portal] ||= {}
        preferences[:freshid_portal].merge!({entrypoint: {id: id, name: name, url: url}})
        save!
      rescue Exception => e
        raise ActiveRecord::Rollback, e
      end
    end

    def update_sso_configured_details(more_sso_configured = false)
      begin
        preferences[:more_sso_configured] = more_sso_configured
        save!
      rescue Exception => e
        raise ActiveRecord::Rollback, e
      end
    end

    def check_and_update_more_sso_configured
      response = get_authentications_from_org(entrypoint_id)
      return if response.blank? || response.parsed_response.blank?
      auth_config = { auth_details: response.parsed_response }
      more_sso_configured = check_more_sso_configured_for_portal(auth_config)
      update_sso_configured_details(more_sso_configured)
    end

    def clear_entrypoint_details
      begin
        preferences[:freshid_portal]&.delete(:entrypoint)
        preferences.delete('sso_redirect')
        save!
      rescue Exception => e
        NewRelic::Agent.notice_error(e, description: "Error while clearing entry point details for portal #{name} --> #{id}")
      end
    end

    def update_portal_details(portal_id)
      preferences[:freshid_portal] = {}
      preferences[:freshid_portal][:portal_id] = portal_id
      save!
    end

    # This method is used to build entrypoint url for respective portals
    def build_entrypoint_url(redirect_uri, options = {})
      query_params = {
          client_id:    FRESHID_V2_CLIENT_ID,
          redirect_uri: redirect_uri
      }
      query_params[:response_type] = Freshid::V2::Constants::CODE_RESPONSE_TYPE if options[:set_response_type].present?
      query_params[:prompt] = Freshid::V2::Constants::CONSENT_PROMPT if options[:show_login]
      query_params[:hd] = options[:account_url] if options[:account_url].present?
      query_params[:login_hint] = options[:login_hint] if options[:login_hint].present?
      query_params[:login_message] = options[:login_message] if options[:login_message].present?
      query_params[:account_id] = options[:fid_account_id] if options[:fid_account_id].present?
      query_params[:target_portal] = options[:target_portal] if options[:target_portal].present?
      entrypoint_url_generator(query_params)
    end

    def entrypoint_url_generator(query_params)
      begin
        entry_url = URI.parse(preferences[:freshid_portal][:entrypoint][:url])
        uri = URI::HTTPS.build(host: entry_url.host, path: entry_url.path, query: URI.encode_www_form(query_params))
        uri.to_s
      rescue Exception => e
        NewRelic::Agent.notice_error(e, description: 'Error while building entrypoint url for login redirection')
        Rails.logger.error "URI parsing failed-> \n#{e.message}\n#{e.backtrace.join("\n\t")}"
      end
    end

    def entrypoint_name
      preferences&.dig(:freshid_portal, :entrypoint, :name) || I18n.t('admin.security.password_security.default')
    end

    def entrypoint_id
      preferences.dig(:freshid_portal, :entrypoint, :id)
    end

    def entrypoint_url
      preferences.dig(:freshid_portal, :entrypoint, :url)
    end

    def freshid_portal_id
      preferences.dig(:freshid_portal, :portal_id)
    end

    def slug
      return unless entrypoint_url.present?
      slug = entrypoint_url.split('/')
      slug.last
    end

    def authentication_details_from_org(default_policy = false)
      return unless account.organisation_domain.present? && (account.freshid_org_v2_enabled? || account.freshid_v2_sso_migration?)
      auth_details = {}
      org_domain = account.organisation_domain
      base_security_url = "https://#{org_domain}/security/agents"
      if entrypoint_id && !default_policy
        auth_details[:policy_name] = entrypoint_name
        auth_details[:edit_url] = "#{base_security_url}/custom-policies/#{entrypoint_id}/edit"
      else
        auth_details[:policy_name] = "default"
        auth_details[:edit_url] = "#{base_security_url}/default"
      end
      query_params = (entrypoint_id && !default_policy) ? {entrypoint_id: entrypoint_id.to_s} : {}
      auth_details.merge!(get_auth_mode_details(org_domain, query_params))
      if User.current&.organisation_admin?
        auth_details[:org_admin] = true
      else
        auth_details[:org_admin] = false
        auth_details[:admin_users] = account.get_org_admin_users&.map { |user| [user.name, user.email] } || []
      end
      auth_details
    end

    def get_auth_modes_for_entrypoint
      query_params = entrypoint_id ? {entrypoint_id: entrypoint_id.to_s} : {}
      auth_details = get_auth_mode_details(account.organisation&.domain, query_params)
      auth_details[:auth_modes].select { |_, value| value }.keys
    end

    def fetch_portal_info
      current_auth_mode = sso_enabled? ? :sso : :password
      freshid_auth_modes = get_auth_modes_for_entrypoint
      {
          portal_id: id,
          portal_name: name,
          portal_url: portal_url,
          migration_status: main_portal ? get_migration_status_for_main_portal(current_auth_mode, freshid_auth_modes) : Portal::MIGRATION_STATUS_MAP.key(preferences.dig(:migration_status, :status) || 0),
          current_auth_mode: current_auth_mode,
          entrypoint_name: entrypoint_name,
          freshid_auth_modes: freshid_auth_modes
      }
    end

    def get_migration_status_for_main_portal(current_auth_mode, freshid_auth_modes)
      migration_info = account.freshid_v2_sso_migration_details
      test_completed = migration_info[:test_completed]&.to_bool || false
      if current_auth_mode.eql?(:password)
        migration_status = freshid_auth_modes.include?(:sso) ? :not_matched : :matched
      else
        migration_status = (test_completed && freshid_auth_modes.include?(:sso)) ? :verified : :not_verified
      end
      migration_status
    end

    def config_matched?
      portal_migration_status = preferences.dig(:migration_status, :status)
      portal_test_completed = preferences.dig(:migration_status, :test_completed)
      return true if portal_migration_status.present? && ((Portal::MIGRATION_STATUS_MAP.key(portal_migration_status).eql?(:verified) && portal_test_completed) || Portal::
        Portal::MIGRATION_STATUS_MAP.key(portal_migration_status).eql?(:matched))
      data = sso_enabled? ? {migration_status: {status: Portal::MIGRATION_STATUS_MAP[:not_verified], test_completed: false}} : {migration_status: {status: Portal::MIGRATION_STATUS_MAP[:not_matched], test_completed: false}}
      update_column(:preferences, preferences.merge(data))
      false
    end

    private

    def login_config_changed_recently?
      login_config.present? && login_config.saved_changes.any?
    end

    def get_auth_mode_details(org_domain, query_params)
      auth_details = { auth_modes: { password: false, magiclink: false, google: false, sso: false } }
      credentials = Freshid::V2::Auth.refresh_client_access_token(org_domain).try(:credentials)
      return auth_details if credentials.blank? || org_domain.nil?
      token = credentials.access_token
      response = HTTParty.get("https://#{org_domain}/api/v2/authentications", headers: { 'Authorization' => "Bearer #{token}" }, query: query_params)
      return auth_details if response.parsed_response.blank?
      response.parsed_response['modules'].each do |authentication_mode|
        next unless authentication_mode['enabled']
        if authentication_mode['type'].eql?('GOOGLE')
          auth_details[:auth_modes][:google] = true
        elsif authentication_mode['type'].eql?('PASSWORD')
          auth_details[:auth_modes][:password] = true
        elsif authentication_mode['type'].eql?('MAGICLINK')
          auth_details[:auth_modes][:magiclink] = true
        else
          auth_details[:auth_modes][:sso] = true
        end
      end
      auth_details
    end
  end
end
