class ProfilesController < ApplicationController
  include RolesHelper
  
   USER_ATTR = [:first_name, :last_name, :job_title, :phone, :mobile, :time_zone, :time_format, :language, :location_id, :reporting_manager_id, avatar_attributes: [:content]].freeze
   AGENT_ATTR = [:signature_html]

   before_action :require_user
   before_action :load_user, only: [:edit, :update, :change_password, :show_api_key]
   before_action :verify_agent, only: :apps
   before_action :load_password_policy, :load_roles, only: :edit
   skip_before_action :check_privilege, except: [:api_key]

   before_action(only: [:create_delegate, :update_delegate, :destroy_delegate]) do |c|
     c.requires_feature :delegate_approvals
   end
   before_action :load_delegate, only: [:edit, :reset_api_key]
   before_action :check_if_rest_group_leader, only: [:edit], if: -> { Account.current.features_included?(:secret_groups) }
   before_action :set_validatable_custom_fields, :set_required_fields, only: :update
   before_action :validate_self_reporting, only: :update
   before_action :load_editable_contact_fields, unless: -> { Account.current.old_sandbox? }
   before_action :remove_non_editable_fields, only: :update, unless: -> { Account.current.old_sandbox? }

  def edit
    respond_to do |format|
      if params[:version]&.eql?('sidemodal')
        @agent = @profile
        @scoreboard_levels = current_account.scoreboard_levels.order("points ASC")
        @work_schedules = current_account.work_schedules if Account.current.work_schedule_enabled?
        format.html { render(partial: 'agents/agent_form_sidemodal') }
      else
        format.html # edit.html.erb
        format.xml  { render xml: @profile }
      end
    end      
  end

  def create
  end

  def update
    update_agent
  end
  
  def reset_api_key
    begin
      # FID Refactoring check do we need to handle this
      current_user.reset_single_access_token
      saved = current_user.save!
      @profile = current_user.customer? ? current_user : current_user.agent    
      flash[:notice] = t("flash.profile.api_key.reset_success")
    rescue => e
      flash[:error] = t("flash.profile.api_key.reset_failure")
    end
    redirect_to edit_profile_url(current_user.id)
  end

  def show_api_key
    if is_assumed_user?
      render json: { access_denied: true }, status: :forbidden
    elsif verify_recaptcha(hostname: current_portal.method(:matches_host?), secret_key: current_account.recaptcha_secret_key)
      api_key = @profile.user.single_access_token
      render json: {success: true, content: render_to_string(partial: "profiles/api_key", formats: [:html], locals: { api_key: api_key })}
    else
      render json: {success: false}
    end
  end

  def api_key
    render json: { access_denied: true }, status: 403 and return if is_assumed_user? || Digest::MD5.hexdigest("user_id:#{current_user.id}") != params['hashval']
    render json: { user_id: current_user.id, api_key: current_user.single_access_token }
  end

  def destroy
  end
  
  def change_password
    @check_session = current_account.user_sessions.new(:email => current_user.email, :password => params[:user][:current_password], :remember_me => false)
    return change_password_from_support if current_account.support_v2_enabled? and request.format.html?
    respond_to do |format|
      if @check_session.save 
        if reset_password
          @check_session.destroy
          current_user_session.destroy
          flash[:notice] = t(:'flash.profile.change_password.success')
          format.js { render js: "window.location = '#{new_user_session_url}';" }
        else
          format.json { render :json => {:success => false, :errors => @user.errors.full_messages.join("<br/>").html_safe}}
        end
      else
        format.json { render :json => {:success => false, :errors => t(:'flash.profile.change_password.failure')}}
      end      
    end
  end

  # Used in Requester Portal (support_v2) to reset passoword
  # Not reusing above 'change_password' as functionality for agent side
  # to remain unchanged even when account.support_v2_enabled is true
  def change_password_from_support
    respond_to do |format|
      if @check_session.save
        if reset_password
          @check_session.destroy
          current_user_session.destroy
          flash[:notice] = t(:'flash.profile.change_password.success')
          format.html { redirect_to support_login_url }
        else
          flash[:error] = @user.errors.full_messages.join("<br/>").html_safe
          format.html { redirect_to support_profile_edit_url }
        end
      else
        flash[:error] = t(:'flash.profile.change_password.failure')
        format.html { redirect_to support_profile_edit_url }
      end
    end
  end

  def reset_password
    return false if params[:user][:password] != params[:user][:password_confirmation] || params[:user][:password].blank?

    @user = current_user
    @user.password = params[:user][:password]
    @user.password_confirmation = params[:user][:password_confirmation]
    @user.active = true #by Shan need to revisit..
    result = @user.save # FID Refactoring check do we need to handle this
    result
  end

  def notification_read
    update_params = { notification_timestamp: Time.now.to_i }
    UserUpdateService.new({ user_params: update_params, user_id: current_user.id }).call
    head 200
  end

  def create_delegate
    begin
      delegate = current_user.create_delegation(params[:delegate])
      respond_to do |format|
        format.json { render json: delegate }
      end
    rescue ActiveRecord::RecordNotUnique
      render json: { error: "A duplicate entry was detected. Please check your input and try again." }, status: :conflict
    end
  end

  def update_delegate
    delegate = current_user.delegation
    delegate.update(params[:delegate])
    respond_to do |format|
      format.json { render :json => delegate }
    end
  end

  def destroy_delegate                                         
    current_user.delegation&.destroy
    respond_to do |format|
      format.json { render :json => {:delegate => nil} }
    end
  end

  def apps
    @installed_apps = current_account.installed_apps_from_cache
    @installed_apps.delete(:slack) if @installed_apps[:slack] && !@installed_apps[:slack].configs_allow_slash_command
    @installed_app_ids = current_user.user_credentials.collect { |cred| cred.installed_application_id }
    render partial: 'profiles/apps'
  end

  def authorize
    begin
      redirect_url = "#{AppConfig['integrations_url'][Rails.env]}/auth/#{params[:app]}?origin=id%3D#{current_account.id}%26portal_id%3D#{current_portal.id}%26user_id%3D#{current_user.id}&state=agent"
      if params[:app] == "slack".freeze
        installed_app = current_account.installed_app_data(params[:app])
        redirect_url << "&team=#{installed_app.configs_team_id}" 
      end
    rescue => e
      NewRelic::Agent.notice_error(e)
      flash[:error] = t(:'integrations.apps.authorize_token_failure')
      redirect_url = edit_profile_path(current_user)
    end
    redirect_to redirect_url
  end 
  
  def revoke
    begin
      user_credential = current_user.user_credentials.find_by(installed_application_id: params[:id])
      user_credential.destroy
      flash[:notice] = "#{t('integrations.apps.revoke_success')}"
    rescue => e
      flash[:error] = "#{t('integrations.apps.revoke_failure')}"
    end
    redirect_to edit_profile_path(current_user)
  end

  def user_credential_install
    begin
      installed_app = current_account.installed_app_data(params[:app])
      user_configs = JSON.parse(get_user_configs(params[:app]))
      Integrations::UserCredential.add_or_update(installed_app, current_user.id, user_configs)
      flash[:notice] = t(:'integrations.apps.authorize_token_successful')
    rescue => e
      NewRelic::Agent.notice_error(e)
      flash[:error] = t(:'integrations.apps.authorize_token_failure')
    end
    redirect_to edit_profile_path(current_user)
  end

private

  def allowed_permit_action?
    [:create_delegate, :update_delegate].include?(action_name.to_sym)
  end

  def accessible_permit_keys
    [:delegatee_id, :notes, :start_date, :end_date]
  end

  def permit_cname
    :delegate
  end

  def verify_agent
    render_request_error :access_denied, 403 if !current_user.agent?
  end

  def load_user
    @profile = current_user.customer? ? current_user : current_user.agent
    @user = current_user
  end

  def load_password_policy
    @password_policy = current_user.agent? ? current_account.agent_password_policy : current_account.contact_password_policy 
  end

  def get_user_configs app
    key_options = { :account_id => current_account.id, :provider => app, :user_id => current_user.id}
    kv_store = Redis::KeyValueStore.new(Redis::KeySpec.new(Redis::RedisKeys::SSO_AUTH_REDIRECT_OAUTH, key_options))
    kv_store.group = :integration
    user_config = kv_store.get_key
    raise "Oauth token is nil" if user_config.nil?
    kv_store.remove_key
    user_config
  end

  def load_delegate
    @delegate = current_user.delegation
  end

  def check_if_rest_group_leader
    approval_required_rest_groups = current_user.groups.approval_required_restricted.where(agent_groups: {leader: true})
    @approval_rest_grp_leader = approval_required_rest_groups.present?
  end

  def update_agent
    if @profile.update(profile_agent_params) && update_user_via_sobj
        profile_update_response(true)
    else
      profile_update_response(false)
    end
    rescue => e
      profile_update_response(false)
  end

  def update_user_via_sobj
    UserUpdateService.new({ user_params: profile_user_params,
                            user_id: @user.id,
                            options: {
                              required_fields: @user.required_fields&.dig(:fields),
                              validatable_custom_fields: @user.validatable_custom_fields&.dig(:fields)
                            }
                          }).call
  end

  def profile_update_response(success)
    message = success ? t("portal.profile.success") : t("js_translations.common.something_went_wrong");
    return render json: { success: success, message: message }
  end

  def profile_agent_params
    params[:agent].delete(:user_id)
    params[:agent].permit(*AGENT_ATTR)
  end

  def profile_user_params
    custom_field_attrs = USER_ATTR + agent_custom_attrs
    permissible_user_attrs = current_account.freshid_enabled? ? (custom_field_attrs - Agent::AGENT_FRESHID_FIELDS) :  custom_field_attrs
    permissible_user_attrs.delete(:reporting_manager_id) unless current_user.privilege?(:manage_agents)
    params[:user].permit(*permissible_user_attrs)
  end

  def validate_self_reporting
    return unless params.dig(:user, :reporting_manager_id).to_s == current_user.id.to_s
    @profile.errors.add(:reporting_manager_id, t('agent_import.errors.self_reporting'))
    render action: :edit
  end

  def agent_custom_attrs
    [{ custom_field: current_user.editable_contact_fields_for_own_profile.filter_map { |cf| cf.name if cf.custom_field? } }]
  end

  def set_required_fields # validation
    @user.required_fields = { fields: current_user.editable_contact_fields_for_own_profile.select(&:required_in_agent_portal),
                              error_label: :label_in_portal }
  end

  def set_validatable_custom_fields
    @user.validatable_custom_fields = { fields: is_assumed_user? ? ::Account.current.contact_form.contact_fields.select(&:custom_field?) : current_user.editable_contact_fields_for_own_profile.select(&:custom_field?),
                                        error_label: :label_in_portal }
  end

  def remove_non_editable_fields
    non_editable_field_names = current_user.non_editable_contact_field_names_for_own_profile
    params['user']['custom_field'].extract! *non_editable_field_names if params['user']['custom_field']
  end

  def load_editable_contact_fields
    @editable_contact_field_names = is_assumed_user? ? ::Account.current.contact_form.contact_fields.pluck(:name) : current_user.editable_contact_fields_for_own_profile.pluck(:name)
  end

protected

  def cname
      @cname ='user'
  end
end
