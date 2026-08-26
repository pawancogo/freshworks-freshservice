class SubscriptionAdmin::AdminSessionsController < ApplicationController

  include AdminControllerMethods
  include TwoFactorAuthentication

  before_action :verify_authenticity_token, only: [:create]
  skip_before_action :check_admin_user_privilege
 
  def index
    redirect_to(admin_subscription_login_path)
  end
 
  def new
    @admin_session = scoper.new
  end
 
  def create
  	email_id = params[:admin_session][:email]
    failed_login_count = get_failed_login_count email_id
    if failed_login_count < Import::Constants::ALLOWED_FAILED_LOGIN_ATTEMPTS
      @admin_session = scoper.new(user_session_params.to_h)
    	user_entered_otp = params[:admin_session][:otp]
    	otp_alive = otp_exists?(email_id)
      required_action = false
      if user_entered_otp && !otp_alive
        flash[:notice] = "Your one time password is expired. Regenerate one." 
        render :action => "new" and return
      end
    	if !otp_alive
    		if @admin_session.valid?
          if is_partner_user?
            redirect_to(root_url(subdomain: partner_domain)) and return
          end
    			flash[:notice] = "We have sent you an email with one time password. Please authenticate using that token"
    			send_otp_via_mail(email_id)
    			@key_exists = true
    		else
          set_failed_login_count(failed_login_count,email_id)
    			flash[:notice] = "Username or password is wrong"
    		end
    	else
    		if validate_otp(email_id,user_entered_otp) && @admin_session.save
    			clear_otp(email_id)
    			flash[:notice] = "Welcome, #{current_user.name}, You have logged in!"
    			redirect_to(root_url) and return
    		else
          @key_exists = otp_alive
          set_failed_login_count(failed_login_count,email_id)
          flash[:notice] = "Your password is wrong or otp is either wrong or expired"
    		end
    	end
    else
      flash[:notice] = "You've exceeded maximum login attempts & wait for an hour to revoke"
      redirect_to(admin_subscription_login_path) and return
    end
    @key_exists = otp_exists?(email_id)
    render :action => "new"
  end
 
  def destroy
    current_user_session.destroy unless current_user_session.nil?
    flash[:notice] = "You are now logged out"
    routing_url = partner_sub_domain? ? partner_import_partner_login_url : admin_subscription_login_url
    redirect_to(routing_url)
  end

  def last_request_update_allowed?
    action_name == "create"
  end

  private

    def scoper
      AdminSession
    end

    def user_session_params
      params.require(:admin_session).permit(:email, :password, :remember_me, :otp)
    end

    def log_file
      @log_file_path = "#{Rails.root}/log/admin_user.log"      
    end 
    
    def logging_format
      @log_file_format = "ip=#{request.env['CLIENT_IP']}, domain=#{request.env['HTTP_HOST']}, controller=#{request.parameters[:controller]}, action=#{request.parameters[:action]}, url=#{request.url}, Time: #{Time.now.utc}, email: #{request.parameters[:admin_session] and request.parameters[:admin_session][:email]} server_ip=#{request.env['SERVER_ADDR']}"     
    end

    def get_failed_login_count email_id
      BaseRedis::SpamWatcher.get_key(failed_login_key(email_id)).to_i
    end 

    def set_failed_login_count(failed_login_count,email_id)
      BaseRedis::SpamWatcher.set_key_and_expiry(failed_login_key(email_id), (failed_login_count+1), 1.hour.to_i)
    end

    def failed_login_key(email_id)
      Itil::RedisKeys::FAILED_ADMIN_LOGIN % {:email_id => email_id}
    end

end