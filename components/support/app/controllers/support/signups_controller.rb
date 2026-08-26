class Support::SignupsController < SupportController

  include Support::SignupsHelper
  include Helpdesk::Permission::User
  include Support::V2::ResponseRenderer
  include ::PortalSelector::ControllerMethods
  
  before_action :check_feature
  before_action :chk_signup_permission, only: [:create]
  before_action :chk_for_logged_in_usr
  before_action :initialize_user
  skip_before_action :verify_authenticity_token
  before_action :set_validatable_custom_fields, :remove_noneditable_fields_in_params,
                :set_required_fields, only: [:create]
  
  def new
    if current_account.support_v2_enabled?
      flash.delete(:error) # prevent flash from appearing on page refresh after signup error
      render_support_v2
    else
      respond_to do |format|
        format.html { set_portal_page :user_signup }
      end
    end
  end
  
  def create
    if verify_recaptcha(model: @user, message: t('captcha_verify_message'), hostname: current_portal.method(:matches_host?), secret_key: current_account.recaptcha_secret_key) && save_user(params, current_portal)
      e_notification = current_account.email_notifications.find_by(notification_type: EmailNotification::USER_ACTIVATION)
      if e_notification.requester_notification?
        flash[:notice] = t(:'activation_link', :email => @user.email)
      else
        flash[:notice] = t(:'activation_link_no_email')
      end
      redirect_to login_url
    else
      render_portal_page
    end
  end

  private

  def save_user(params, portal)
    params[:user][:support_sign_up] = true if Account.current&.login_with_alias?
    target_portal = WorkspaceStrategies::Helpers::Portal.fetch('target_portal', current_portal)
    workspace_id = find_workspace_by_domain(get_domain_from_email(params[:user][:email]), current_portal) if current_portal.present? && target_portal && !::Account.current.multiple_portals_itsm_enabled?
    if workspace_id.nil? && target_portal && !::Account.current.multiple_portals_itsm_enabled?
      @user.errors.add(:base, 'User is not allowed to signup in this portal')
      return
    end
    if workspace_id.present?
      workspace = Account.current.workspaces_from_cache_by_display_ids[workspace_id.to_i]
      @user.errors.add(:base, CustomTranslate.by_strategy('ticket.errors.cannot_create_user_in_inactive_workspace')) and return unless workspace.active?
      params[:user][:workspace_users_attributes] = { workspace_id: workspace_id }
    end
    user_service_obj = UserCreateService.new({
                         user_params: params[:user],
                         portal: portal,
                         portal_selection: strict_portal_selection,
                         options: {
                           required_fields: @user.required_fields&.dig(:fields),
                           validatable_custom_fields: @user.validatable_custom_fields&.dig(:fields)
                         }
                       })
    unless user_service_obj.call
      @user_portal_access_error = user_service_obj.portal_access_error if user_service_obj.portal_access_error.present?
      return nil
    end
    @user = user_service_obj.user
  end

    def remove_noneditable_fields_in_params # validation
      profile_field_names = current_account.contact_form.customer_signup_invisible_contact_fields.map(&:name)
      params[:user][:custom_field].extract! *profile_field_names unless params[:user][:custom_field].nil?
      params[:user].extract! *profile_field_names # except! pushed into Hash Class in will_paginate plugin
    end

    def initialize_user
      # initializing & assigning in the same line causes errors (account_id is not assigned first)
      @user = current_account.users.new
      @user.support_sign_up = true if Account.current&.login_with_alias?
    end

    def set_required_fields # validation
      required_signup_fields = customer_signup_fields.select{ |field| 
                    (field.field_type == :default_email) ? true : field.required_in_portal }
      @user.required_fields = { :fields => required_signup_fields, 
                                :error_label => :label_in_portal }
    end

    def set_validatable_custom_fields
      @user.validatable_custom_fields = { :fields => current_account.contact_form.custom_contact_fields, 
                                          :error_label => :label_in_portal }
    end

    def chk_for_logged_in_usr
      if !preview? && logged_in?
        redirect_to send(Helpdesk::ACCESS_DENIED_ROUTE)
      end
    end

    def chk_signup_permission
      return if params.dig(:user, :email).present? && has_signup_permission?(params.dig(:user, :email), current_account)
      redirect_on_signup_permission_fail(current_account, current_portal.id)
    end

    def render_portal_page
      if current_account.support_v2_enabled?
        flash[:error] = @user_portal_access_error || @user.errors.full_messages.join(', ')
        return render_support_v2
      end
      set_portal_page :user_signup
      render action: :new
    end

    def render_support_v2
      @current_page_token = 'user_signup'
      render_response(payload: { fields: custom_signup_fields_json })
    end

    def custom_signup_fields_json
      ContactFieldBlueprint.render_as_json(customer_signup_fields, view: :support)
    end

    def check_feature
      return if current_account.portal_config?(:signup_link)
      render file: Rails.root.join('public', '403.html'), status: status, layout: false
    end
end