class ActivationsController < SupportController

  before_action :check_privilege, only: [:send_invite, :mark_user_as_verified]
  before_action :load_user, only: [:mark_user_as_verified, :send_invite]
  before_action :check_contact_or_agent_privilege, only: [:send_invite]
  before_action :check_organization_admin_and_password_policy, only: [:mark_user_as_verified]
  before_action :check_user_active?, only: [:mark_user_as_verified]
  skip_before_action :portal_context, only: [:send_invite]
  skip_before_action :check_privilege, :verify_authenticity_token, only: [:new, :create]
  
  def send_invite
    if @user and @user.has_email? and !(@user.active? && @user.primary_email.verified?)
      portal = nil
      if current_account.multiple_portals_itsm_enabled?
        result = ::PortalSelector.resolve_current(@user, current_portal)
        portal = result.portal
        return handle_no_portal_access if portal.blank?
      else
        portal = @user.get_portal unless @user.agent?
        portal ||= current_portal
      end
      unless @user.agent?
        if portal
          portal.make_current
          portal_specific_email_config = portal.primary_email_config
        end
      end
      @user.deliver_activation_instructions!((portal), true, (portal_specific_email_config || current_account.primary_email_config))
    end
    respond_to do |format|
      format.html { 
        flash[:notice] = t('users.activations.send_invite_success') 
        redirect_back(fallback_location: root_path)
      }
      format.js { 
        render :json => { :activation_sent => true }
      }
    end
  end

  def handle_no_portal_access
    respond_to do |format|
      format.html do
        flash[:notice] = t('users.activations.send_invite_portal_access_failure')
        redirect_back(fallback_location: root_path)
      end
      format.js do
        render json: { activation_sent: false, error: { message: t('users.activations.send_invite_portal_access_failure') } }
      end
    end
  end

  def new
    @user = current_account.users.find_using_perishable_token(params[:activation_code], 1.weeks) 
    if @user.nil?
      flash[:notice] = t('users.activations.code_expired')
      return redirect_to new_password_reset_path
    end
    load_password_policy
    set_portal_page :activation_form
  end  

  def new_email
    @email = current_account.user_emails.find_email_using_perishable_token(params[:activation_code],
                 1.weeks)
    if @email.nil?
      flash[:notice] = t('users.activations.code_expired')
    else
      if !@email.user.active? or @email.user.crypted_password.blank?
        @user = @email.user
        load_password_policy
        set_portal_page :activation_form 
        return
      else
        if @email.verified?
          flash[:notice] = t('merge_contacts.email_activated')
        else
          @email.mark_as_verified
          flash[:notice] = t('merge_contacts.new_email_activation')
        end
      end
    end
    redirect_to home_index_path
  end


  def create
    unless params[:perishable_token].blank? 
      @user = current_account.users.find_by(perishable_token: params[:perishable_token])
    end
    return redirect_to support_login_url, :flash =>{:notice => t('flash.general.access_denied')} if @user.nil?

    if @user && @user.activate!(params)
      flash[:notice] = t('users.activations.success')
      @current_user = @user
      redirect_to(root_url) if grant_day_pass_for_portal
    else
      load_password_policy
      set_portal_page :activation_form
      render :action => :new
    end
  end

  def mark_user_as_verified
    begin
      @user.mark_verified(current_portal) ? render_verify_success_msg : render_verify_error_msg
    rescue Exception => e
      Rails.logger.error("Error while marking the user as verified - #{e.message}")
      render_verify_error_msg
    end
  end

  protected

    def cname
      "users" #possible dead code
    end

    def scoper
      current_account.users #possible dead code
    end

  private
    def load_password_policy
      @password_policy = @user.agent? ? current_account.agent_password_policy : current_account.contact_password_policy
    end

    def permit_cname
      :user
    end

    def allowed_permit_action?
      action_name.eql?('create')
    end

    def accessible_permit_keys
      %i(name password password_confirmation)
    end

    def check_mark_user_as_verified_flags
      return unless @user
      @user.mark_user_as_verified_enabled?
    end

    def check_organization_admin_and_password_policy
      access_denied and return unless mark_user_as_verified_feature_allowed?
      render_verify_error_msg and return unless current_account.org_password_policy_enabled?
    end

    def check_user_active?
      return if @user.not_activated?
      flash[:error] = t("mark_user_verified.active_user_error")
      render json: { success: false }, status: :unprocessable_entity
    end

  def check_contact_or_agent_privilege
    return if @user.blank?

    privilege_to_validate = @user.agent? ? :manage_agents : :manage_contacts
    access_denied unless current_user.privilege?(privilege_to_validate, options: { account_level_access: true })
  end

    def mark_user_as_verified_feature_allowed?
      check_mark_user_as_verified_flags && !current_account.msp_enabled? && current_user.privilege?(:admin_tasks) && current_user.organisation_admin?
    end

    def load_user
      return if params[:id].blank?
      @user = current_account.users.find_by(id: params[:id])
    end

    def render_verify_error_msg
      error_message = @user.agent? ? :agent_error : :requester_error
      flash[:error] = t("mark_user_verified.#{error_message}")
      render json: { success: false }, status: :unprocessable_entity
    end

    def render_verify_success_msg
      success_message = @user.agent? ? :agent_success : :requester_success
      flash[:notice] = t("mark_user_verified.#{success_message}")
      render json: { success: true }, status: :ok
    end
end
