class SubscriptionAdmin::SubscriptionUsersController < ApplicationController

  include AdminControllerMethods
  before_action :verify_authenticity_token, only: [:reset_password]
  before_action :set_selected_tab
  before_action :check_super_admin_role, only: :update

  skip_before_action :check_admin_user_privilege, only: [:show, :reset_password]
  before_action :check_manage_admin_privilege, only: [:show, :reset_password]

  def index
    @admin_user = scoper.order(active: :desc, role: :desc).all
  end

  def new
    @admin_user = scoper.new
    @roles =  scoper::ADMIN_ROLES_KEYS_BY_NAME
  end

  def create
    pass = generate_pass
    params[:admin_user][:role] = AdminUser::ADMIN_ROLES_KEYS_BY_NAME[params[:admin_user][:role]] if private_api?
    user = AdminUser.new({:name => params["admin_user"]["name"], :email => params["admin_user"]["email"], :role => params["admin_user"]["role"], :password => pass, :password_confirmation => pass ,:active => true})
    puts "Password: #{pass}"
    user.active = true
    if user.save
      SecurityEmailNotification.admin_user_activation_instructions({:url => request.host,:name => user.name,:user_email => user.email,:password => pass}).deliver_custom
      flash[:notice] = "User Successfully Created and activation instructions has been sent to mail"
      status_code = 200
    else
      puts "Error: #{user.errors.inspect}"
      flash[:notice] = "User Not created, Reason: #{user.errors.inspect}"
      status_code = 400
    end
    if private_api?
      render :json => {status: flash[:notice]} , :status => status_code
    else
      redirect_to :action => 'index'
    end
  end

  def generate_pass(size = 8)
    arr = ['@', '#', '$', '&', '_']
    charset = %w{ a A b B c C d D e E z Z x X y Y p P q Q}
    key = (0...size).map{ charset.to_a[rand(charset.size)] }.join
    "#{key}#{arr.sample}#{rand(1..9)}"
  end

  def show
    @admin_user = scoper.find(params[:id])
    @roles =  scoper::ADMIN_ROLES_KEYS_BY_NAME
  end

  def update
    if private_api?
      @admin_user = scoper.find_by(email: params[:email])
      if @admin_user.nil? || !@admin_user.active?
        render :json => {status: "No Record found."} , :status => 400
      elsif params.dig(:admin_user, :role).present?
        update_params = { role: params[:admin_user][:role] }
        @admin_user = UserUpdateService.new({ user_params: update_params, user_id: @admin_user.id }).call
        render json: { status: 'Role updated.' }, status: 200
      else
        @admin_user.toggle!("active")
        render :json => {"active" => @admin_user.active?} , :status => 200
      end
    else
      @admin_user = scoper.find(params[:id])
      if(params[:admin_user] && params[:admin_user][:role].present?)
        update_params = { role: params[:admin_user][:role] }
        @admin_user = UserUpdateService.new({ user_params: update_params, user_id: @admin_user.id }).call
        flash[:notice] = "Role updated."
        redirect_to admin_subscription_users_path
      else
        @admin_user.toggle!("active")
        respond_to do |format|
          format.json {render :json => {"active" => @admin_user.active?}}
        end
      end
    end
  end

  def reset_password
    @check_session = AdminSession.new(:email => current_user.email, :password => params[:admin_user][:password])
    if @check_session.valid? && change_password
      flash[:notice] = 'Password Changed successfully'
      @check_session.destroy
      current_user_session.destroy
      redirect_to admin_subscription_login_path
    else
      if @check_session.valid?
        flash[:notice] = 'Invalid password format. Must have
                            "At least one upper case letter,
                              At least one lower case letter,
                              At least one digit,
                              At least one special character,
                              Minimum 8 in length" (or)
                              New password & Password confirmation are not matching'
      else
        flash[:notice] = "Wrong password"
      end

      redirect_back(fallback_location: root_path)
    end
  end

  def reset_password_by_root_user
    if change_password
      respond_to do |format|
        format.html do
          flash[:notice] = "Password changed successfully"
          redirect_to admin_subscription_users_path
        end
        format.json { render json: { status: "Password Updated successfully for the requested user" }, status: 200 }
      end
    else
      error_msg = 'Invalid password format. Must have
                            "At least one upper case letter,
                              At least one lower case letter,
                              At least one digit,
                              At least one special character,
                              Minimum 8 in length" (or)
                              New password & Password confirmation are not matching'

      respond_to do |format|
        format.html do
          flash[:notice] = error_msg
          redirect_back(fallback_location: root_path)
        end
        format.json { render json: { status: error_msg } , status: 400 }
      end
    end
  end

  def private_api?
    params[:authorization_token].present?
  end

  private
  def scoper
    AdminUser
  end

  def set_selected_tab
    @selected_tab = :admin_users
  end

  def check_admin_user_privilege
    check_user_previlege(:manage_admin)
  end

  def check_super_admin_role
    unless current_user.has_role?(:manage_admin)
      flash[:notice] = "Not authorized to do this action!!!"
      redirect_to(admin_subscription_login_path)
    end
  end

  def check_manage_admin_privilege
    user_access = false
    if current_user.id==params[:id].to_i || check_admin_user_privilege
      user_access = true
      new_domain = is_partner_user? ? partner_domain : nil
      redirect_to(root_url(subdomain: new_domain.to_sym)) if new_domain
    end
    user_access
  end

  def change_password
    return false if params[:admin_user][:new_password] != params[:admin_user][:password_confirmation]
    if params[:id]
      @admin_user = (private_api? && params[:email]) ? scoper.find_by(email: params[:email]) : scoper.find(params[:id])
    else
      @admin_user = current_user
    end
    @admin_user.password = params[:admin_user][:new_password]
    @admin_user.password_confirmation = params[:admin_user][:password_confirmation]
    @admin_user.active = true
    @admin_user.save
  end
end