class PasswordResetsController < SupportController
  include Freshid::ControllerMethods
  include Support::V2::ResponseRenderer
  skip_before_action :check_privilege, :verify_authenticity_token, raise: false
  before_action :require_no_user
  before_action :load_user_using_perishable_token, only: [:edit, :update]
  before_action :load_password_policy, only: :edit
  before_action :set_native_mobile
  before_action only: :create do |_|
    redirect_to_freshid_login if freshid_agent?(params[:email]) && !is_native_mobile?
  end
  before_action only: [:edit, :update] do |_|
    access_denied if freshid_agent?(@user.email) || @user.blocked?
  end
 
  def new
    flash.keep(:notice)
    redirect_to support_login_path
  end
  
  def create
    @user = current_account.user_emails.user_for_email(params[:email])
    if @user && !@user.blocked?
      @user.deliver_password_reset_instructions! current_portal
      message = t(:'flash.password_resets.email.success')
	    respond_to do |format|
          format.html {
          flash[:notice] = message
          redirect_to root_url
        }
        format.nmobile {
          render :json => {:server_response => message, :reset_password => 'success'}
        }
      end	    
    else
	  message = t(:'flash.password_resets.email.success')
      respond_to do |format|
        format.html {
          flash[:notice] = message	  
    	    redirect_to root_url
    		}
        format.nmobile {
          render :json => {:server_response => message, :reset_password => 'failure'}
        }
      end
    end
  end
  
  def edit
    render_portal_page
  end

  def update
    @user.password = params[:user][:password]
    @user.password_confirmation = params[:user][:password_confirmation]
    @user.active = true #by Shan need to revisit..
    if @user.password.present? && (@user.password == @user.password_confirmation) && @user.save
      flash[:notice] = t(:'flash.password_resets.update.success')
      redirect_to root_url
    else
      load_password_policy
      render_portal_page
    end
  end

  private
    def load_user_using_perishable_token
      @user = current_account.users.find_using_perishable_token(params[:id],1.weeks)
      unless @user
        flash[:notice] = t(:'flash.password_resets.update.invalid_token')
        redirect_to root_url
      end
    end

    def load_password_policy
      @password_policy = @user.agent? ? current_account.agent_password_policy : current_account.contact_password_policy
    end

    def render_portal_page
      return render_support_v2 if current_account.support_v2_enabled?
      set_portal_page :password_reset
      render action: :edit
    end

    def render_support_v2
      flash[:error] = build_error_messages(@user.errors[:base]) if @user.errors.present?
      render_response
    end

    def build_error_messages(error_list)
        return error_list[0] if error_list.length == 1
        error_list = error_list.collect { |msg| content_tag('li', msg) }.join(" ").html_safe
        content_tag('ul', error_list)
    end
end
