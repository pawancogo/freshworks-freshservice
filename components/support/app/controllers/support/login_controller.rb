class Support::LoginController < SupportController

	include Redis::RedisKeys
	include Redis::TicketsRedis
	include SsoUtil
	include Freshid::ControllerMethods
	include Support::V2::ResponseRenderer

	MAX_ATTEMPT = 5
	SUB_DOMAIN = "freshdesk.com"

  before_action :set_custom_flash_message
  skip_before_action :check_account_state
  skip_before_action :check_account_restriction, raise: false
  before_action :store_web_request_info, only: :create
  after_action :set_domain_cookie, :add_agent_to_round_robin, only: :create
  before_action :authenticate_with_freshid, only: :new, if: :freshid_integration_enabled_and_not_logged_in?
  before_action only: :create do |_|
    @freshid_agent = true if params[:user_session].try(:[], :email) && freshid_agent?(params[:user_session][:email])
  end

	def new
    if current_portal.sso_enabled? and check_request_referrer
		  sso_login_page_redirect #TODO : change this to allow different sign on for customer and agent
		elsif params[:new_account_signup] or current_account.freshid_org_v2_enabled?
			redirect_back_or_default('/') || return if logged_in?
			redirect_to_freshid_login
		else
			return render_support_v2 if current_account.support_v2?
			@user_session = current_account.user_sessions.new
			respond_to do |format|
				format.html { set_portal_page :user_login }
			end
		end
	end

	def create
    @user_session = current_account.user_sessions.new(user_session_params.to_h)

    @user_session.web_session = true

    if verify_captcha? && !@freshid_agent && @user_session.save
      @current_user_session = current_account.user_sessions.find
      @current_user = @current_user_session.record

      handle_stale_session_and_redirect
    else
      verify_session_errors
    end
  end

	private

    def verify_captcha?
      @verify_captcha = (params[:'g-recaptcha-response'] ? verify_recaptcha(hostname: current_portal.method(:matches_host?), secret_key: current_account.recaptcha_secret_key) : true )
    end

    def handle_stale_session_and_redirect
      if @current_user_session && !@current_user && @current_user_session.stale_record && @current_user_session.stale_record.password_expired
        stale_user = @current_user_session.stale_record
        stale_user.reset_perishable_token!
        redirect_to(edit_password_reset_path(stale_user.perishable_token))
      else
        remove_old_filters if @current_user.agent?

        # Unable to put 'grant_day_pass_for_portal' in after_action due to double render
        redirect_back_or_default('/') if grant_day_pass_for_portal
      end
    end

    def user_session_params
      params.require(:user_session).permit(:email, :password, :remember_me)
    end

		def note_failed_login
			user_info = params[:user_session][:email] if params[:user_session]
			logger.warn "Failed login for '#{user_info.to_s}' from #{request.remote_ip} at #{Time.now.utc}"
	    end

      def show_recaptcha?
        unless @verify_captcha
          @user_session.errors.add(:base, t("captcha_verify_message"))
          @show_recaptcha = true
          return
        end
        if params[:'g-recaptcha-response'] || has_reached_max_attempt?
          @show_recaptcha = true
        end
      end

      def has_reached_max_attempt?
        @user_session.attempted_record && @user_session.attempted_record.failed_login_count >= MAX_ATTEMPT
      end

	    def handle_deleted_user_login
	    	if params[:user_session] && !(params[:user_session][:email].blank? || params[:user_session][:password].blank?)
	    		login_user = current_account.all_users.find_by(email: params[:user_session][:email])
	    		if !login_user.nil? && login_user.deleted?
		    		@user_session.errors.clear
					@user_session.errors.add(:base,I18n.t("activerecord.errors.messages.contact_admin"))
				end
	    	end
	    end

      def remove_old_filters
        session_id = session[:session_id]
        remove_tickets_redis_key(HELPDESK_TICKET_FILTERS % { account_id: current_account.id, user_id: current_user.id, session_id: session_id })
      end

      def check_request_referrer
        request.referrer ? (URI(request.referrer).path != "/login/normal") : true
      end

    def set_domain_cookie
    	if @current_user and @current_user.helpdesk_agent? and current_portal
     		cookies[:helpdesk_url] = { :value => current_portal.host, :domain => SUB_DOMAIN, :httponly => true, :secure => true }
     	end
    end

    def set_custom_flash_message
      flash[:notice] = session.delete(:flash_message) if session[:flash_message]
    end

    def verify_session_errors
      note_failed_login
      show_recaptcha?
      @user_session.errors.add(:base, I18n.t("authlogic.error_messages.general_credentials_error")) if @freshid_agent
      handle_deleted_user_login
      render_portal_page
    end

    def render_portal_page
      return render_support_v2 if current_account.support_v2?

      set_portal_page :user_login
      render action: :new
    end

    def render_support_v2
      flash.delete("recaptcha_error") # SupportV2 renders flash message from session.errors
      render_response
    end
end

