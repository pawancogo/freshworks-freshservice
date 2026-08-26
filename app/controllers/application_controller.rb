# Filters added to this controller apply to all controllers in the application.
# Likewise, all the methods added will be available for all controllers.

class ApplicationController < ActionController::Base
  include Msp::Controller::WorkspaceAccess
  include FreshserviceSdk::Msp::Controller::Callbacks
  include FreshserviceSdk::WorkspaceStrategies::ModuleConfig

  layout :choose_layout
  helper_method :form_authenticity_token
  before_action :determine_pod

  include ::ApplicationConcern
  # to be included after ApplicationConcern to override select_shard
  include ::InfraConcerns::AroundReplicaExtension
  # creating a separate concern as the previous ones is shared between api app controller and this
  include ::ApplicationLayoutConcern
  around_action :select_shard

  before_action :set_current_account, :set_shard_for_payload, :set_msg_id, :set_client_ip
  include ::UtilityConcerns::StrongParameters
  include DefaultLocaleConcern
  include SslRequirement
  include Authority::FreshdeskRails::ControllerHelpers
  include CspHelper

  before_action :set_trace_baggage, if: -> { Account.current.present? }

  before_action :deprecated_auth_used?, if:-> { api_call? && Account.current&.disable_user_pass_api_auth? }
  before_action :block_api_v1_request, if:-> { Account.current&.deprecate_api_v1? && can_block_api_v1_request? }
  before_action :check_agent_access, only: [:get_feedback]
  skip_before_action :check_privilege, only: [:get_feedback]

  before_action :check_account_restriction, unless: :api_call?
  before_action :check_account_state, except: [:show, :index]
  before_action :redirect_to_workspace_selection, if: :workspace_setup_pending?
  before_action :set_time_zone, :check_day_pass_usage, :check_session, :persist_user_agent, :set_cache_buster, :remove_pjax_param

  before_action :add_csp_report_only_header, if: :csp_report_only_mode?
  before_action :add_csp_header, if: :csp_strict_mode?
  before_action :add_referrer_header

  include ::ApplicationErrorHandlers
  
  include AuthenticationSystem
  include Itil::AuthenticationSystem
  include HelpdeskSystem  
  include SubscriptionSystem
  include Mobile::MobileHelperMethods
  include ActionView::Helpers::DateHelper
  # https://stackoverflow.com/questions/40979186/using-dom-idobj-within-controller-to-set-variable
  include ActionView::RecordIdentifier
  helper Marketplace::ApiHelper
  helper Admin::GettingStartedHelper
  helper ModernUiHelper
  include Admin::GettingStartedHelper
  
  # https://nvisium.com/blog/2014/09/10/understanding-protectfromforgery.html
  protect_from_forgery with: :exception
  skip_before_action :verify_authenticity_token
  before_action :verify_authenticity_token, :set_account_cookies, if: :web_request?
  before_action :check_privilege_of_original_user, if: :is_assumed_user?
  
  helper_method :pjax_request?,:is_hybrid?, :multi_account_msp_enabled?, :us_pod?
  before_action :redirect_to_signup_user_activation_page, if: :signup_user_activation_pending?
  before_action :redirect_to_questionnaire_setup_page, if: -> { questionnaire_setup_mandatory_enabled? && questionnaire_setup_pending? }

  def set_trace_baggage
    OpenTelemetry::Trace.current_span.set_attribute(
			'account.id', Account.current.id
		)
  end
 
  def check_account_state
    unless current_account.active? 
      respond_to do |format|
        account_suspended_hash = {:account_suspended => true}

        format.xml { render :xml => account_suspended_hash.to_xml }
        format.json { render :json => account_suspended_hash.to_json }
        format.nmobile { render :json => account_suspended_hash.to_json }
        format.js { render :json => account_suspended_hash.to_json }
        format.widget { render :json => account_suspended_hash.to_json }
        format.html do
          if privilege?(:manage_account)
            flash[:notice] = t('suspended_plan_info')
            return redirect_to(current_account.subscription_url)
          else
            flash[:notice] = t('suspended_plan_admin_info', :email => current_account.admin_email) 
            redirect_to send(Helpdesk::ACCESS_DENIED_ROUTE) 
          end
        end
      end
    end
  end

  def check_account_restriction
    if current_user && current_user.agent? && current_account.subscription.restricted?#avoiding restriction for collabrtr & reqstr
      respond_to do |format|
        format.html { 
          if privilege?(:manage_account)
            return redirect_to(subscription_url)
          else
            redirect_to helpdesk_formatted_dashboard_path
          end
        }
      end
    end
  end
  
  def set_time_zone
    TimeZone.set_time_zone
  end
  
  def activerecord_error_list(errors)
    error_list = '<ul class="error_list">'
    error_list << errors.collect do |e, m|
      "<li>#{e.to_s.humanize unless e.to_s == "base"} #{m}</li>"
    end.to_s << '</ul>'
    error_list.html_safe
  end
  
  def wrong_portal
    render :partial => "errors/error_page", :locals => 
      {
        :title => t(:'wrong_portal.title'),
        :description => t(:'wrong_portal.content_not_available')
      }
  end
  
  # Check set_current_account method in api_applciation_controller if this method is modified.
  def set_current_account
    begin
      current_account.make_current
      User.current = current_user
      Thread.current[:original_user_rec] = @original_user
      log_mkp_source_header if request.headers['x-mkp-source'].present?
    rescue ActiveRecord::RecordNotFound
    rescue ActiveSupport::MessageVerifier::InvalidSignature
      handle_unverified_request
    end    
  end

  def show_password_expiry_warning
    if current_user and current_user.password_expiry and flash.blank? and web_request? and current_user.login_via_password?
      #get the remaining time for expiry in minutes
      time_to_expiry = (current_user.password_expiry - Time.now.utc).ceil
      flash[:notice] = t('flash.password_expiry', :time_in_words => time_ago_in_words((time_to_expiry).seconds.from_now)) if time_to_expiry < 60.minutes && time_to_expiry > 0
    end
  end

  def set_cache_buster
    response.headers.merge!(CACHE_BUSTER_HEADERS)
  end

  def check_anonymous_user
    access_denied unless logged_in?
  end

  # can these be private/protected?
  def msp_enabled?
    defined?(@is_msp) ? @is_msp : @is_msp = current_account.features_included?(:msp_plugin)
  end

  def multi_account_msp_enabled?
    defined?(@is_msp_acc) ? @is_msp_acc : @is_msp_acc = current_account.features_included?(:multi_account_msp)
  end

  def msp_content_change(content, ele = {})
    msp_enabled? ? I18n.t("#{content}_msp", **ele) : I18n.t(content, **ele)
  end

  def department_search_enabled?
    current_account.department_search_enabled?
  end

  def get_feedback
    SubscriptionNotifier.get_feedback(current_account, current_user, params).deliver_custom #if Rails.env.production? || Rails.env.staging?
    head :ok
  end 

  def params_hash(param)
    return param.to_h.with_indifferent_access if param.respond_to?(:to_h)
    param
  end

  def admin_module
    false # can be overriden in individual admin modules if esm ACL logic needs to be applied for current workspace.
  end

  def global_module?
    return true if admin_module && mod.present? && strictly_global?
    super
  end

  def mod
    nil # can be overriden in individual admin modules with the respective module name.
  end

  protected
    # Possible dead code
    def silence_logging
      @bak_log_level = logger.level 
      logger.level = Logger::ERROR
    end

    # Possible dead code
    def revoke_logging
      logger.level = @bak_log_level 
    end

    def remove_pjax_param
      params.delete('_pjax')
    end

    def support_portal_request?
      request.referer.present? && URI(request.referer).path.starts_with?('/support/')
    end

  private
    # https://github.com/rails/rails/issues/6311
    def allow_iframe_requests
      response.headers.delete(IFRAME_HEADER)
    end

    # since rescue_from is not capturing InvalidAuthenticityToken, wrapped under begin/rescue & moved session clearance in rescue block due to unreachable code
    def handle_unverified_request
      begin
        super
      rescue ActionController::InvalidAuthenticityToken
        clear_current_session
        render file: Rails.root.join('public/422.html'), status: :unprocessable_entity, layout: false
      end
    end

    def clear_current_session
      cookies.delete 'user_credentials'
      current_user_session.destroy unless current_user_session.nil?
      @current_user_session = @current_user = nil
    end

    def request_host
      @request_host ||= request.host
    end

    def allowed_permit_action?
      # Template method - If allowed permit action is present alter permitted params
      # for strong params
    end

    def permit_cname
      nscname
    end

    def api_call?
      params[:format] && params[:format].eql?("json".freeze)
    end

    CSP_HEADER_SIZE_LIMIT = 8192 # bytes

    def add_csp_header
      csp_value = content_security_policy
      Rails.logger.tagged("csp-header") { Rails.logger.info("[ size: #{csp_value.bytesize} bytes ] for account #{Account.current.id}") }
      if Account.current&.mee_csp_revamp_enabled? && csp_value.bytesize > CSP_HEADER_SIZE_LIMIT
        Rails.logger.warn("[csp-header] : size #{csp_value.bytesize} bytes exceeds limit of #{CSP_HEADER_SIZE_LIMIT} bytes for account #{Account.current.id}")
        return
      end
      response.headers["Content-Security-Policy"] = csp_value
    end

    def add_referrer_header
      response.headers["Referrer-Policy"] = "strict-origin-when-cross-origin"
    end

    def csp_strict_mode?
      defined?(@current_account) ? current_account.csp? : false
    end

    def add_csp_report_only_header
      response.headers["Content-Security-Policy-Report-Only"] = content_security_policy + " report-uri #{AppConfig['csp'][Rails.env]['report_url']};"
    end

    def content_security_policy
      Account.current.try(:mee_csp_revamp_enabled?) ? Csp::Generator.new(request: request).csp_urls : csp_policies
    end

    def authenticate_service_token
      if request.headers["Authorization"] =~ /^Token (.*)/
        auth = AuthHelper.check_jwt_format(request.headers["Authorization"])
        jwt_valid = AuthHelper.validate_service_token(auth) if auth.present?
        render json: { access_denied: true }, status: 401 and return unless jwt_valid
      else
        render json: { access_denied: true }, status: 401 and return
      end
    end

    def deprecated_auth_used?
      return unless ActionController::HttpAuthentication::Basic.has_basic_credentials?(request)
      username, _ = ActionController::HttpAuthentication::Basic.user_name_and_password(request)
      render json: { access_denied: true }, status: 200 and return if username&.include?('@')
    end

    def log_mkp_source_header
      Rails.logger.tagged("X-MKP-SOURCE") { Rails.logger.info(request.headers['x-mkp-source']) }
    end

    def web_or_mob_req?
      (web_request? && !request.headers["Authorization"]) || is_native_mobile?
    end

  def can_block_api_v1_request?
    return false if web_or_mob_req? || Rails.env.test? || !api_call?
    api_v1 = api_v1_req?(request.path)
    return false if !api_v1 || (api_v1 && (!headers_present? || allowlist_token?(request.headers['Authorization']) || allowlist_mkp_header?(request.headers['x-mkp-source'])))
    Thread.current[:api_v1_blk] = true
    return true
  end

    def block_api_v1_request
      render json: { message: "Deprecated API" }, status: :gone and return
    end

    def check_privilege_of_original_user
      clear_assumed_session && access_denied unless original_user_obj.present? && current_user.present? && allowed_to_assume_identity?(original_user_obj, current_user)
    end

    def api_admin_module?
      false
    end

  def set_user_from_heimdall_headers
    begin
      super
    rescue => e
      Rails.logger.error("Error while authenticating - via server side session mgmt #{e.message}\n#{e.backtrace.join("\n")}")
      return
    end
  end
end
