# frozen_string_literal: true
require 'json/jwt'

class ApiFreshidController < ApiApplicationController

  include Freshid::CallbackMethods
  include Helpdesk::Permission::Util
  include StrongParams::User
  include Users::Helper
  include Support::SignupsHelper
  include ParserUtil
  include ::DewHelper

  skip_before_action :before_load_object, :load_object, :after_load_object
  skip_before_action :check_privilege, only: [:create_user, :delete_user]
  skip_before_action :check_freshid_account, only: [:save_agent_detail], raise: false
  before_action :check_whitelist_domain, :validate_user_email, only: [:create_user]
  before_action :validate_freshid_client_token, only: [:create_user, :delete_user]
  before_action :load_user_by_freshid_uuid, only: [:delete_user]
  before_action :build_user_params, :assign_protected_attributes, only: [:create_user]
  before_action_for_account :validate_msp_portal_url_and_set_workspace_id, mode: :msp, only: [:create_user]
  before_action_for_account :build_workspace_users_attributes, mode: :msp, only: [:create_user]

  def user_info
    # getting freshid user info.
    freshid_user_info = get_user_info(params["old_email"].to_s, params["new_email"].to_s)
    # Checking new email is existing user.
    existing_user = other_user_with_email_in_current_account(params["new_email"].to_s, params["user_id"])
    user_alias_taken = email_already_taken_as_alias?(params["new_email"], params["old_email"].present?, params["old_email"]) if(Account.current.login_with_alias?)
    # Getting profile url in case of existing user
    # Or profile url of Freshid User if logged in user is an Org Admin.
    profile_url = get_profile_url ({
      freshid_user_info: freshid_user_info,
      existing_user: existing_user
    }) if session[:_fid_state].present?
    @response_data = {
      user_info: freshid_user_info,
      existing_user: existing_user.present?,
      profile_url: profile_url,
      org_admin: api_current_user.organisation_admin?
    }
    @response_data.merge!({user_alias_taken: user_alias_taken}) if(Account.current.login_with_alias?)
    @response_data.merge!(WorkspaceStrategies::Helpers::User.fetch('client_params_inclusion', params["new_email"])) if params["for_agent"] && params["new_email"].present?
    render "/response"
  end

  def create_user
    user_create_sobj = UserCreateService.new({user_params: @user_params})
    @item = user_create_sobj.call
    if @item
      @response_data = params[cname]
      @response_data[:meta] = {
        responseType: :user,
        created: @item.created_at.iso8601,
        lastModified: @item.updated_at.iso8601
      }
      @response_data[:workspace] = {
        id: @item.member_workspaces.first.id
      } if @item.member_workspaces.present? && @belongs_to_workspace_id.present?
      render '/response'
    else
      @item = user_create_sobj.user
      render_custom_errors(@item)
    end
  end

  def delete_user
    @item.skip_freshid = true
    if @item.destroy
      head 204
    else
      render_custom_errors(@item)
    end
  end

  def save_agent_detail
    @response_data = { success: true }
    render '/response' and return if current_account.get_force_migration_accepted_agent_data.present?
    send_support_email if params.dig('support_help_needed')
    current_account.set_force_migration_accepted_agent_data({
      'id': current_user.id,
      'email': current_user.email,
      'name': current_user.name,
      'timestamp': Time.now.utc,
      'support_help_needed': params.dig('support_help_needed')
    })
    current_account.remove_force_migration_to_freshid_v2
    render '/response'
  end

  private

    def allowed_permit_action?
      [:create_user].include?(action_name.to_sym)
    end

    def accessible_permit_keys
      super | contact_permit_keys
    end

    def send_support_email
      sso_type = account.portals&.map(&:sso_options)&.map { |portal| SsoUtil::SSO_TYPE_BY_VAL[portal[:sso_type]] if portal.present? }&.compact&.flatten&.join(',')
      UserNotifier.send_with_sidekiq(:send_support_email_selfserv, Account.current, current_user, sso_type)
    end

    def check_whitelist_domain
      # additional check to avoid false positive
      return if current_account.restricted_helpdesk? && current_account.helpdesk_permissible_domains_from_cache.blank?
      head 412 and return unless valid_permissible_domain?(params.dig(cname, :email))
    end

    def load_user_by_freshid_uuid
      authorization = current_account.authorizations.select('user_id').find_by(uid: params[:id])
      head 404 and return if authorization.nil?
      @item = current_account.users.find_by(id: authorization.user_id)
      head 404 and return if @item.nil?
    end

    def private_api_user_check?
      return true if [:create_user, :delete_user].include?(action)
      super
    end

    def validate_freshid_client_token
      if current_account && params.key?(:entryPointId) && !(match_any_entrypoint?(params[:entryPointId].to_s))
        render_request_error(:invalid_credentials, 401) and return
      end
      render_request_error(:invalid_credentials, 401) and return if (request.headers["Authorization"] =~ /^Bearer (.*)/).nil?
      begin
        jwks = JSON::JWK::Set.new(get_json_web_keys_from_freshid)
        jwt_data = JSON::JWT.decode($1, jwks)
      rescue => e
        Rails.logger.info "Exception on Freshid JWT Auth - #{e.message}"
        render_request_error(:invalid_credentials, 401) and return
      end
    end

    def get_json_web_keys_from_freshid
      response = HTTParty.get("https://#{FRESHID_V2_END_POINT}/.well-known/jwks.json")
      response.parsed_response
    end

    def build_user_params
      @user_params = {
        email: params.dig(cname, :email),
        first_name: params.dig(cname, :name, :middleName).present? ? "#{params.dig(cname, :name, :firstName)} #{params.dig(cname, :name, :middleName)}" : params.dig(cname, :name, :firstName),
        last_name: params.dig(cname, :name, :lastName),
        address: build_address_attribute,
        phone: find_phone_number(:work),
        mobile: find_phone_number(:mobile),
        job_title: params.dig(cname, :jobTitle),
        deleted: params.dig(cname, :status).eql?('DELETED'),
        language: params.dig(cname, :locale).nil? ? current_portal.language : User::FRESHID_LANGUAGE_MAPPING[params.dig(cname, :locale)&.to_sym],
        time_zone: params.dig(cname, :timezone).nil? ? current_account.time_zone : params.dig(cname, :timezone)
      }
      @user_params
    end

    def build_workspace_users_attributes
      @user_params[:workspace_users_attributes] = { workspace_id: @belongs_to_workspace_id }
    end

    def assign_protected_attributes
      @user_params[:user_emails_attributes] = build_user_emails_attribute
      @user_params[:active] = params.dig(cname, :status).eql?('ACTIVATED')
      @user_params[:freshid_user_id] = params.dig(cname, :id)
      @user_params[:skip_freshid] = true
      @user_params[:jit_user] = true
    end

    def build_user_emails_attribute
      user_email_attributes = {}
      index = 1
      params.dig(cname, :emails).each do |email_detail|
        is_primary = email_detail[:primary]
        email_index = is_primary ? '0' : index.to_s
        user_email_attributes[email_index] = {
          'email' => email_detail[:value],
          'primary_role' => is_primary ? "1" : "0"
        }
        index += 1 unless is_primary
      end
      user_email_attributes
    end

    def build_address_attribute
      primary_address = params.dig(cname, :addresses)&.detect { |address| address[:primary] == true }
      return if primary_address.nil?
      "#{primary_address[:streetAddress]} #{primary_address[:locality]} #{primary_address[:region]} #{primary_address[:postalCode]} #{primary_address[:country]}"
    end

    def find_phone_number(type)
      params.dig(cname, :phoneNumbers).each do |phone_details|
        return phone_details['value'] if phone_details['type'].eql?(type.to_s)
      end
      nil
    end

    def get_user_info(old_email, new_email)
      # Creating a instance variable to use in get_profile_url method.
      @freshid_user = User.freshid_user_class.find_by_email(new_email)
      return if @freshid_user.blank?
      user_info = user_info_hash(User.new, @freshid_user.as_json.symbolize_keys)[:user]
      if current_account.freshid_org_v2_enabled?
        user_info[:profile_image] = "https://#{current_account.organisation_domain}/api/v2/users/#{@freshid_user.id}/image?variant=LARGE"
        if Account.current.emb_modern_ui_switcher? && !classic_ui_enabled?
          theme = (User.current.theme_preference == 'system') ? 'LIGHT' : current_user.theme_preference.upcase
          user_info[:profile_image] = "https://#{current_account.organisation_domain}/api/v2/users/#{@freshid_user.id}/image?variant=LARGE&avatar_theme=#{theme}"
        end
      end
      user_info
    end

    def get_profile_url(args)
      email_changed = params["new_email"].present? && params["new_email"].casecmp(params["old_email"]) != 0
      return user_path(args[:existing_user].id) if args[:existing_user].present? && email_changed
      prof_url = nil
      # In case of Freshid V2 and Logged user is Org Admin and Search user in Freshid.
      if current_account.freshid_org_v2_enabled? && @freshid_user && args[:existing_user].present?
        # Hardcoding the user profile URL to freshid page.
        if api_current_user.email == params["new_email"]
          prof_url = Freshid::V2::UrlGenerator.profile_url("")
        elsif api_current_user.organisation_admin?
          prof_url = User.generate_freshid_profile_url(current_account.organisation_domain, @freshid_user.id)
        end
      end
      prof_url
    end

    def check_freshid_account
      access_denied unless current_account.freshid_integration_enabled?
    end

    def match_any_entrypoint?(entrypoint_id)
      current_account.portals.each do |portal|
        if portal.entrypoint_id.to_s.eql?(entrypoint_id)
          return true
          break
        end
      end
      false
    end

    def validate_user_email
      email = params.dig(cname, :email)
      render_request_error(:duplicate_value, 409) and return if current_account.user_emails.exists?(email: email)
    end

    def validate_msp_portal_url_and_set_workspace_id
      portal_url = params.dig(cname, :portalUrl)
      # Remove schema from portal URL before checking
      head :precondition_failed and return if portal_url.nil?
      portal = get_portal
      head :precondition_failed and return if portal.nil?

      email_domain = get_domain_from_email(params.dig(cname, :email))
      @belongs_to_workspace_id = find_workspace_by_domain(email_domain, portal)
      head :precondition_failed and return if @belongs_to_workspace_id.nil?
      @belongs_to_workspace_id
    end

    def get_portal
      portal_url = params.dig(cname, :portalUrl)
      # Remove schema from portal URL before checking
      return if portal_url.nil?
      # temp hack to be removed after testing
      portal_url = portal_url.match(/value:\s*"(.*?)"/)[1] if portal_url.match?(/value:\s*"(.*?)"/)
      uri = URI.parse(portal_url)
      portal_url = uri.host if uri.host.present?
      portal = current_account.portals.find_by(portal_url: portal_url)
      portal = current_account.main_portal if portal.nil? && current_account.full_domain == portal_url
      return portal
    end
end
