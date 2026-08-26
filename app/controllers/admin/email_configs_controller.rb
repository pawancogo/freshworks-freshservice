# frozen_string_literal: true

require "httparty"

class Admin::EmailConfigsController < Admin::AdminController
  include MailboxValidator
  include GettingStarted::AccountOnboardingConcern

  verify_workspace_access! mod: :email_settings_and_mailboxes
  before_action :strip_params, :sanitize_oauth_params, only: [:create, :update, :validate_mailbox_details]
  before_action :set_default_values_for_oauth, only: [:create, :update]
  # ModelControllerMethods introduces build_object and load_object callbacks.
  # these callbacks need to be run after set_default_values_for_oauth.
  # prepending this before_action in this class however would cause issues with setting current_account
  # hence - including this module after setting the above callback.
  include ModelControllerMethods
  before_action only: [:new, :create] do |c|
    c.requires_feature :multiple_emails
  end

  before_action :load_departments, :load_application, only: [:new, :edit]
  before_action :load_departments_with_configs, :assign_non_compliance_mailbox_data, only: :index
  before_action :load_custom_mailbox_errors, only: :edit
  before_action :check_if_verified?, only: :make_primary
  before_action :valid_default_freshservice_mailbox?, only: [:create, :update], if: -> { default_freshservice_mailbox? }
  before_action :can_update_department?, only: :update
  after_action :save_onboarding_progress, only: [:create, :update], if: -> { can_save_progress? } # this code will be removed soon while we are making the Onboarding Guide as a separate PLG service
  
  def index
    @email_config = Workspace.current.primary_email_config
    @global_email_configs = Workspace.current.global_email_configs.includes(:imap_mailbox, :smtp_mailbox, :group)
    @account_additional_settings = current_account.account_additional_settings
  end

  def existing_email
    email_config = Workspace.current.all_email_configs.find_by(reply_email: params[:email_address])
    if email_config.nil?
      render :json => { :success => true, :message => "" }
    else
      render :json => { :success => false, :message => t('admin.products.form.email_address_present') }
    end
  end

  def new
    @imap_mailbox = @email_config.build_imap_mailbox
    @smtp_mailbox = @email_config.build_smtp_mailbox
    @groups = fetch_agent_groups
    if request.xhr?
      render :partial => "itil/getting_started/custom_mailbox"
    end
  end

  def edit
    @groups = fetch_agent_groups
    @imap_mailbox = (@email_config.imap_mailbox || @email_config.build_imap_mailbox)
    @smtp_mailbox = (@email_config.smtp_mailbox || @email_config.build_smtp_mailbox)
  end
  
  def update
    @email_config.imap_mailbox.error_type = MailboxConstants::RUNNING if @email_config.imap_mailbox
    @email_config.smtp_mailbox.error_type = MailboxConstants::RUNNING if current_account.custom_mailbox_enhancements? && @email_config.smtp_mailbox
    @email_config.is_shared_mailbox = ActiveModel::Type::Boolean.new.cast(params[:is_shared_mailbox]) || false
    if request.xhr?
      render json: {status: @email_config.update(params[:email_config])}
    else
      if @email_config.update(params[:email_config])
        respond_to do |format|
          format.html  do
            flash[:notice] = I18n.t('email_configs.mailbox_update_success')
            redirect_to redirect_url
          end
          format.js 
        end
      else
        update_error
        render :action => 'edit'
      end
    end
  end

  def validate_mailbox_details
    verify_result = verify_mailbox_details_with_service
    response_data = { success: verify_result[:success], msg: verify_result[:msg], imap_user_name: verify_result[:imap_user_name], smtp_user_name: verify_result[:smtp_user_name], is_shared_mailbox: verify_result[:is_shared_mailbox] }
    response_data[:imap_error] = verify_result[:imap_error] if verify_result[:imap_error]
    response_data[:smtp_error] = verify_result[:smtp_error] if verify_result[:smtp_error]
    render json: response_data
  end

  def test_email
    if params[:esm_onboarding_guide].eql?('true')
      template_type = Workspace::TEMPLATE_TYPE_BY_ID[Workspace.current.template_type]
      email_onboarding_data = Workspace.current.try(:default_workspace?) ? Config.nuo_progress_config.dig(:setup_email) : Config.onboarding_progress_ws_config(Workspace.current).dig(:ws_setup_email)
      email_config = email_onboarding_data.nil? ? current_account.primary_email_config : current_account.email_configs.find_by(reply_email: email_onboarding_data)
      EmailConfigNotifier.send_with_sidekiq(:test_email, email_config,
        I18n.t("user_onboarding.setup_email.sample_email_template.#{template_type}.subject"), I18n.t("user_onboarding.setup_email.sample_email_template.#{template_type}.msg"))
    else
      EmailConfigNotifier.send_with_sidekiq(:test_email, Workspace.current.primary_email_config)
    end
    render json: { email_sent: true}
  end
  
  def make_primary
    if @email_config.update(primary_role: true)
      flash[:notice] = t('flash.email_settings.make_primary.success_v2', reply_email: @email_config.reply_email).html_safe
    end
    redirect_to redirect_url
  end
  
  def register_email
    @email_config = nil
    if current_user.is_account_admin?
      @email_config = current_account.all_email_configs.find_by(activator_token: params[:activation_code])
    else
      current_user.workspaces.each do |ws|
        @email_config = ws.all_email_configs.find_by(activator_token: params[:activation_code])
        break if @email_config.present?
      end
    end
    if @email_config
      unless @email_config.active
        @email_config.active = true
        flash[:notice] = t(:'flash.email_settings.activation.success',
            reply_email: @email_config.reply_email) if @email_config.save
      else
        flash[:warning] = t(:'flash.email_settings.activation.already_activated',
            reply_email: @email_config.reply_email)
      end
    else
      flash[:warning] = t(:'flash.email_settings.activation.invalid_code')
    end
    redirect_to url_generator('/admin/email_configs', workspace_id: @email_config&.workspace_id )
  end

  def deliver_verification
    @email_config = scoper.find(params[:id])

    remove_bounced_email(@email_config.reply_email) # remove the email from bounced email list so that 'resend verification' will send mail again.

    @email_config.set_activator_token
    @email_config.save

    flash[:notice] = t(:'flash.email_settings.send_activation.success', 
        :reply_email => @email_config.reply_email)

    redirect_back(fallback_location: root_url)
  end

  def personalized_email_enable
    Workspace.current.update_preferences(:personalized_email_replies, true)
    post_process
  end

  def personalized_email_disable
    Workspace.current.update_preferences(:personalized_email_replies, false)
    post_process
  end

  def toggle_disable_agent_forward
    Workspace.current.update_preferences(:disable_agent_forward, :toggle)
    post_process
  end

  def toggle_email_spam_enabled
    Workspace.current.update_preferences(:email_spam_enabled, :toggle)
    post_process
  end

  def reply_to_email_enable
    Workspace.current.update_preferences(:reply_to_based_tickets, true)
    post_process
  end

  def reply_to_email_disable
    Workspace.current.update_preferences(:reply_to_based_tickets, false)
    post_process
  end

  def destroy
    @email_config = scoper.find(params[:id])
    unless @email_config.can_delete_mailbox?
      flash[:notice] = t('email_configs.delete_primary_email')
      redirect_to action: :index and return
    end
    @email_config.destroy
    respond_to do |format|
      format.html do
        flash[:notice] = t('email_configs.delete_success')
        redirect_to action: :index
      end
      format.json { head :ok }
    end
  end

  def create
    @obj.is_shared_mailbox = ActiveModel::Type::Boolean.new.cast(params[:is_shared_mailbox]) if params.key?(:is_shared_mailbox)
    if request.xhr?
      render json: {status: @obj.save}
    else
      if @obj.save
        flash[:notice] = create_flash
       
        respond_to do |format|
        format.html do
           redirect_to redirect_url
        end
      end
      else
        create_error
        render :action => 'new'
      end
    end
  end

  private

  def allowed_permit_action?
    [:create, :update].include?(action_name.to_sym)
  end

  def accessible_permit_keys
    [
      :name, :reply_email, :group_id, :to_email, :department_id, :avatar, :profile_name,
      imap_mailbox_attributes: mailbox_permit_keys | [:folder, :delete_from_server],
      smtp_mailbox_attributes: mailbox_permit_keys | [:domain]
    ]
  end

  def mailbox_permit_keys
    fields = [:_destroy, :user_name, :password, :server_name, :port, :use_ssl, :authentication]
    fields |= [:id] if action_name.eql?('update')
    fields
  end

  def permit_cname
    cname
  end

    # This method uses email platform service api to remove the supplied email from the bounce list
    def remove_bounced_email(bounced_email_addr)
      return if bounced_email_addr.blank?
      begin
        headers = { Authorization: EMAIL_SERVICE_CONFIG[:token], 'Content-Type': 'application/json' }
        client = ServiceHelpers::ServiceClient.new(headers, {emailAddress: bounced_email_addr, action: 'delete'}.to_json, 'post', EMAIL_SERVICE_CONFIG[:mailbox][:suppression_list_url], :custom_mailbox)
        response = client.make_request
        response_hash = JSON.parse(response.body)
        Rails.logger.info "Error while removing bounce email : #{response_hash}" unless response_hash['Status'].eql?('Success')
      rescue => e
        NewRelic::Agent.notice_error(e)
      end
    end

    def check_if_verified?
      @email_config = scoper.find(params[:id])
      return if @email_config && @email_config.active?
      flash[:warning] = t('flash.email_settings.make_primary.failure')
      redirect_back_or_default redirect_url
    end

    def load_departments
      @departments = current_account.departments
    end

    def load_departments_with_configs
      # loading only email config specific departments instead of all to avoid the iterations in the index.html.erb file
      department_ids = current_account.all_email_configs.where.not(department_id: nil).pluck(:department_id)
      @departments = department_ids.present? ? current_account.departments.where("id in (?)", department_ids).includes(email_configs: [:imap_mailbox, :smtp_mailbox, :group]) : []
    end

    def load_application
      @gmail_app = Integrations::Application.find_by(name: Integrations::Constants::APP_NAMES[:gmail])
      @outlook_app = Integrations::Application.find_by(name: Integrations::Constants::APP_NAMES[:outlook])
    end

    def sanitize_oauth_params
      params[:imap_oauth] = params[:imap_oauth].to_s.to_bool
      params[:smtp_oauth] = params[:smtp_oauth].to_s.to_bool
    end

    def check_user_workspace
      access_denied if !WorkspaceStrategies::Visible.new(module_type: :email_settings_and_mailboxes, workspace: Workspace.current).call || @current_workspace.nil?
    end

  protected
    def scoper
      Workspace.current.all_email_configs
    end

    def post_process
      current_account.reload 
      flash[:notice] = t(:'email_configs.config_saved_message')
      render :partial => 'show_message' 
    end
 
    def human_name
      I18n.t('email_configs.email')
    end
  
    def create_flash
      @obj.oauth? ? I18n.t('email_configs.oauth_mailbox_succ_msg') : I18n.t('email_configs.email_added_succ_msg_v2')
    end
    
    def create_error #Need to refactor this code, after changing helpcard a bit.
      load_departments
      @groups = fetch_agent_groups
      @imap_mailbox = @email_config.build_imap_mailbox
      @smtp_mailbox = @email_config.build_smtp_mailbox
    end
    
    def update_error
      load_departments
      @groups = fetch_agent_groups
      @imap_mailbox = @email_config.imap_mailbox || @email_config.build_imap_mailbox
      @smtp_mailbox = @email_config.smtp_mailbox || @email_config.build_smtp_mailbox
    end

    def load_custom_mailbox_errors
      @imap_error = @email_config.imap_mailbox.error_type_name if @email_config.imap_mailbox
      return unless current_account.custom_mailbox_enhancements? && @email_config.smtp_mailbox
      @smtp_error = @email_config.smtp_mailbox.error_type_name
    end

    def set_default_values_for_oauth
      return if !params[:imap_oauth] && !params[:smtp_oauth]
      refresh_token = get_refresh_token
      provider_type = params[:provider].eql?('gmail') ? MailboxConstants::GOOGLE_AUTHENTICATION_TYPE : MailboxConstants::MICROSOFT_AUTHENTICATION_TYPE
      if params[:email_config][:smtp_mailbox_attributes] && params[:smtp_oauth]
        params[:email_config][:smtp_mailbox_attributes][:password] = refresh_token
        params[:email_config][:smtp_mailbox_attributes][:authentication] = provider_type
      end
      return if params[:email_config][:imap_mailbox_attributes].nil? || !params[:imap_oauth]
      params[:email_config][:imap_mailbox_attributes][:password] = refresh_token
      params[:email_config][:imap_mailbox_attributes][:authentication] = provider_type
    end

    def valid_default_freshservice_mailbox?
      helpdesk_email = params[:email_config][:reply_email]
      email_domain = helpdesk_email.split('@').last.downcase
      return unless MailboxConstants::PUBLIC_EMAIL_DOMAINS.include?(email_domain)
      msg = I18n.t('email_configs.default_mailbox_public_domain_error_v2')
      action_name.eql?('create') ? render_new_action(msg) : render_edit_action(msg)
    end

    def default_freshservice_mailbox?
      params.dig(:email_config, :smtp_mailbox_attributes, :_destroy)&.to_bool
    end

    # We can link the department to the mailbox only for the MSP accounts, so all the error message based on the MSP.
    def can_update_department?
      if @email_config.primary_role? && department_change? && department_has_multiple_config?
        render_edit_action(t('flash.email_settings.update_department.failure_warning_msp2', name: @email_config.department.name))
      # edge case - if trying to associate company for the global primary mailbox
      elsif department_change? && @email_config.id == current_account.primary_email_config.id
        render_edit_action(t('flash.email_settings.update_department.failure_warning_msp3'))
      end
    end

    def department_change?
      params[:email_config][:department_id].to_i != @email_config.department_id.to_i
    end

    def department_has_multiple_config?
      @email_config.department_id && current_account.all_email_configs.where(department_id: @email_config.department_id).count > 1
    end

    def assign_non_compliance_mailbox_data
      @dkim_non_compliance_mailbox_ids = []
      @public_custom_domain_mailbox_ids = []
      Workspace.current.all_email_configs.includes(:smtp_mailbox).each do |email_config|
        next if email_config.reply_email.blank? || email_config.smtp_mailbox.present?
        domain = email_config.reply_email.split('@').last.downcase
        next if mailbox_with_fs_domain?(domain)
        @public_custom_domain_mailbox_ids << email_config.id && next if public_custom_domain_mailbox?(domain)
        @dkim_non_compliance_mailbox_ids << email_config.id if email_config.dkim_config.nil? || (email_config.dkim_config.present? && email_config.dkim_config.status != Admin::DkimConfig::STATUS['verified'])
      end
    end

    def public_custom_domain_mailbox?(domain)
      MailboxConstants::PUBLIC_EMAIL_DOMAINS.any? do |public_domain|
        public_domain = Regexp.escape(public_domain)
        domain =~ /(^.*\.#{public_domain}$)|(^#{public_domain}$)/
      end
    end

    def mailbox_with_fs_domain?(domain)
      fs_domain = AppConfig['base_domain'][Rails.env]
      fs_domain = Regexp.escape(fs_domain)
      domain =~ /(^.*\.#{fs_domain}$)|(^#{fs_domain}$)/
    end

    def fetch_agent_groups
      WorkspaceStrategies::Scoper::Base.new(mod: :groups_from_cache, workspace: Workspace.current).call
    end

    def render_new_action(msg)
      flash[:warning] = msg
      create_error
      render action: :new
    end

    def render_edit_action(msg)
      flash[:warning] = msg
      update_error
      render action: :edit
    end
end
