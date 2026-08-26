# frozen_string_literal: true
class Mobile::SettingsController < ApplicationController
  include ApplicationHelper
  include Mobile::Constants
  include Mobile::Controllers::JwsHelper
  include Mobile::Controllers::Setting
  include Freshid::ControllerMethods

  skip_before_action :verify_authenticity_token, only: :mobile_login
  skip_before_action :check_privilege, only: [:mobile_login, :install_app, :get_qr_code]
  # not sure where require_user is appended to the callback chain
  skip_before_action :require_user, only: :mobile_login, raise: false

  skip_around_action :select_shard, only: :mobile_login
  skip_before_action :determine_pod, only: :mobile_login
  skip_before_action :set_current_account, only: :mobile_login
  skip_before_action :check_account_state, :check_account_restriction, only: :mobile_login
  skip_before_action :set_time_zone, :check_day_pass_usage, only: :mobile_login
  skip_before_action :set_locale, only: :mobile_login

# Return full_domain @params cname; @authetication SHA2
  def mobile_login
      # header json string
      # {'id':'...','times':'...','app_version':'1.2.3','api_version':1,'mobile_type':1,'os_version':'1.1.1','domain_name':'something','device_desc':'moto-g'}
      # Remove the SSO options from response after migrating all accounts to FreshID v2
      result_code = MOBILE_API_RESULT_PARAM_FAILED
      sso_enabled = false
      google_signin_enabled = false
      sso_logout_url = ""
      full_domain = ""
      block_normal_login = false
      org_v2_login_url = ""
      org_v2_logout_url = ""
      org_v2_enabled = false
      org_domain = ""
      org_v2_prompt = ""
      org_v2_slug = ""
      org_v2_client_id = ""
      mobile_server_side_session_client_id = ""
      default_sso_url = ""
      account_mode = ""
      cloud_type = ""
      target_url = ""
      er_server_side_session_mgmt = false
      unless request.headers['Request-Id'].nil?
        request_data = JSON.parse(request.headers['Request-Id'])
        sha_generated = OpenSSL::HMAC.hexdigest('sha512',MobileConfig['secret_key'],request_data['times'])
        req_param = get_token_cname_request(request)
        if sha_generated == request_data['id']
          domain_mapping = ShardMapping.lookup_with_domain(req_param[:cname])
          # Some customers send email in place of domain which fails at this line and returns 500 as valid domain mapping isn't there for email. So handling it to send failure response.
          render json: { result_code: result_code } and return unless domain_mapping
          if domain_mapping.pod_info == PodConfig['CURRENT_POD']
            Sharding.select_shard_of(domain_mapping.account_id) do
              Sharding.run_on_replica do
                account = Account.fetch_by_id(domain_mapping.account_id)
                unless account.nil?
                  begin
                    # Account.current is required to build FreshID v2 login and logout URLs
                    account.make_current
                    full_domain = account.full_domain
                    if full_domain.casecmp(req_param[:cname]).zero?
                      portal = account.main_portal_from_cache
                    else
                      portal = account.portals.find_by(portal_url: req_param[:cname])
                    end
                    portal ||= account.main_portal_from_cache
                    if portal.main_portal?
                      target_url = account.full_domain
                    else
                      target_url = portal.host
                    end
                    sso_enabled = portal.sso_enabled?
                    sso_logout_url = portal.sso_logout_url if sso_enabled
                    google_signin_enabled = account.features_included?(:google_signin)
                    block_normal_login = account.block_normal_login?
                    org_v2_login_url = freshid_v2_mobile_authorize_url(Account.current, portal) if org_v2_enabled = account.freshid_org_v2_enabled?
                    org_v2_logout_url = freshid_v2_mobile_logout_url if org_v2_enabled
                    org_domain = account.organisation_domain
                    org_v2_slug = get_slug_from_entry_point(portal.entrypoint_url)
                    org_v2_client_id = FRESH_ID_V2_CONFIG[:mobile_auth_client_id_v2]
                    mobile_server_side_session_client_id = FRESH_ID_V2_CONFIG[:mobile_server_side_session_client_id]
                    org_v2_prompt = Freshid::V2::Constants::CONSENT_PROMPT
                    default_sso_url = portal.default_sso_url
                    account_mode = account.mode
                    cloud_type = account.cloud_type.to_s
                    er_server_side_session_mgmt = true if account.er_server_side_session_mgmt?
                  ensure
                    Account.reset_current
                  end
                end
              end
            end
            result_code = MOBILE_API_RESULT_SUCCESS  # Success
            attestation = get_attestation(req_param[:jws_token], req_param[:cname], req_param[:play_integrity])
            response_data = { sso_logout_url: sso_logout_url, sso_enabled: sso_enabled, full_domain: full_domain,
                     result_code: result_code, google_signin_enabled: google_signin_enabled,
                     block_normal_login: block_normal_login, attestation: attestation, org_v2_login_url: org_v2_login_url,
                     org_v2_logout_url: org_v2_logout_url, org_v2_enabled: org_v2_enabled, org_domain: org_domain, org_v2_client_id: org_v2_client_id,
                     org_v2_slug: org_v2_slug, org_v2_prompt: org_v2_prompt, default_sso_url: default_sso_url, account_mode: account_mode, cloud_type: cloud_type,
                     target_url: target_url }
            response_data[:server_side_session_client_id] = mobile_server_side_session_client_id if er_server_side_session_mgmt
            render json: response_data
          elsif PodConfig['CURRENT_POD'] == "poduseast1"
              pod_name = domain_mapping.try(:pod_info)
              if params[:version]&.to_s == "v2"
                response_data = { sso_logout_url: sso_logout_url, sso_enabled: sso_enabled, full_domain: full_domain,
                result_code: result_code, google_signin_enabled: google_signin_enabled,
                block_normal_login: block_normal_login, attestation: attestation, org_v2_login_url: org_v2_login_url,
                org_v2_logout_url: org_v2_logout_url, org_v2_enabled: org_v2_enabled, org_domain: org_domain, org_v2_client_id: org_v2_client_id,
                org_v2_slug: org_v2_slug, org_v2_prompt: org_v2_prompt, default_sso_url: default_sso_url,
                regional_domain: "#{MobileConfig['mobile_login'][pod_name][Rails.env]}", account_mode: account_mode, cloud_type: cloud_type}
                render json: response_data
              else
                redirect_url = "@mobile_redirect_#{pod_name}"
                response.headers["X-Accel-Redirect"] = redirect_url
                response.headers["X-Accel-Buffering"] = "off"
                redirect_to redirect_url
              end
          end
        else
          #Failure case 2 : sha mismatch
          result_code = MOBILE_API_RESULT_SHA_FAIL
          render json: { result_code: result_code }
        end
      else
        result_code = MOBILE_API_RESULT_PARAM_FAILED
        render json: { result_code: result_code }
      end
  end

  def install_app
    if %w(mac iphone).any? { |apple| request.user_agent.downcase.include? apple }
      redirect_to IPHONE_MOBILE_APP_DOWNLOAD_LINK
    else
      redirect_to ANDROID_MOBILE_APP_DOWNLOAD_LINK
    end
  end

  def get_qr_code
    portal_url = main_portal? ? current_account.host : current_portal.portal_url
    install_app_url = "#{current_account.url_protocol}://#{portal_url}/install-app"
    qr_code_png = generate_qr_code(install_app_url)
    @json_response = (qr_code_png || {} ).to_json
    render '/json_response'
  end

# Mobile devices to fetch admin level settings
  def mobile_pre_loader
    render json: {
      ff_feature: false,
      view_social: false,
      portal_name: current_account.portal_name ,
      portal_id: current_account.id ,
      host_name: current_account.host ,
      user_id: current_user.id,
      view_ci: current_user.can_view_ci ,
      manage_ci: current_user.can_manage_ci,
      delete_ci: current_user.can_delete_ci
    }
  end

  def email_template
    # Added safe navigation here as global ws will not have service_request_approval templates
    template = get_context.email_notifications.find_by(notification_type: MOBILE_EMAIL_TEMPLATE[params[:templateType]])&.agent_template&.to_s
    render :json => {template: template}
  end

  def get_context
    return current_account if params[:workspaceId].blank?
    Workspace.single_workspace_mode ? current_account.workspaces.primary_workspace : current_account.workspaces.find_by(display_id: params[:workspaceId])
  end

  def get_token_cname_request(request)
    req_param = Hash.new
    if request.post?
      payload = JSON.parse request.raw_post
      jws_token = payload['jws-token']
      cname = payload['cname']
      play_integrity = payload['play_integrity']
     else
      jws_token = request.headers['jws-token']
      cname = params[:cname]
      play_integrity = params[:play_integrity]
    end
    req_param[:jws_token] = jws_token if jws_token
    req_param[:cname] = cname
    req_param[:play_integrity] = play_integrity if play_integrity
    return req_param
  end

  private

  def mobile_login_eu(request_id, req_param, pod_name)
    options = Hash.new
    options[:timeout] = MobileConfig['timeout']
    options[:headers] = {"Request-Id" => request_id}
    post_params = { "cname" => req_param[:cname] }
    options[:body] = post_params.to_json
    options[:body] = post_params.merge!({ "jws-token" => req_param[:jws_token] }).to_json if req_param[:jws_token]
    request_eu = HTTParty::Request.new(Net::HTTP::Post, "#{MobileConfig['mobile_login'][pod_name][Rails.env]}/mobile/settings/mobile_login", options)
    parsed_response = nil
    begin
      response = request_eu.perform
      parsed_response = response.parsed_response if response.code == 200
    rescue Exception => e
      NewRelic::Agent.notice_error(e, {"description": "Mobile Login EU Failed :#{req_param[:cname]}"})
      raise e
    end
    parsed_response
  end

  def generate_qr_code(install_app_url)
    qr_code = RQRCode::QRCode.new(install_app_url)
    qr_code_png = qr_code.as_png(
      bit_depth: 1,
      border_modules: 0,
      color_mode: ChunkyPNG::COLOR_GRAYSCALE,
      color: 'black',
      file: nil,
      fill: 'white',
      module_px_size: 6,
      resize_exactly_to: false,
      resize_gte_to: false,
      size: 140
    )
    return Base64.encode64(qr_code_png.to_s)
  end

  def get_attestation(jws_token, cname, play_integrity)
    return {} unless jws_token && cname
    if play_integrity
      verify_jwt_tokens_with_play_integrity(jws_token, cname)
    else
      verify_jwt_tokens(jws_token, cname)
    end
  end
end
