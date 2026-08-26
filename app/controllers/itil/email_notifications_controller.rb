# frozen_string_literal: true

class Itil::EmailNotificationsController < Admin::AdminController
  include LiquidSyntaxParser
  include RestrictPlaceholdersMethods
  include Email::NotificationHelper

  before_action :validate_global_workspace
  verify_workspace_access! mod: :email_notifications
  before_action_for_account :validate_notification_type, mode: :itsm
  before_action_for_account :validate_notification_type_msp, mode: :msp
  before_action :itil_feature_or_ticket_module?
  before_action :validate_user_email_status, :validate_notification_content, :validate_liquid, only: :update
  before_action :load_email_notification, :only => [:update, :toggle, :edit, :update_agents]
  before_action :get_supported_languages, :only => [:index, :edit, :module_notification]
  before_action :validate_params, only: :edit
  before_action :validate_business_agent_modules, if: -> { User.current.business_agent? }
  before_action :log_and_store_cname_params, only: [:update, :toggle, :update_agents]
  before_action :validate_restricted_placeholders, only: [:update], unless: -> { Account.current.old_sandbox? }
  before_action :validate_edit_placeholders, only: [:edit], unless: -> { Account.current.old_sandbox? }

  # Added ticket as part of global notifications because user_invite and workspace notifications are classified under ticket
  GLOBAL_NOTIFICATION_TYPE = [:ticket, :project, :fr_project, :user, :journey].freeze
  HELPDESK_CONST = [:ticket, :task].freeze
  OTHER_CONST = [:cmdb, :contract, :project, :purchase_order, :fr_project, :oncall_scheduling, :status_page, :user, :journey].freeze
  JOURNEY_NOTIFICATION_TYPE = 'journey'.freeze
  BUSINESS_AGENT_PERMISSIBLE_MODULES = %(ticket task fr_project).freeze
  TEMPLATES = %w(agent_template requester_template cc_notifications reply_template workspace_notifications).freeze

  def index
    @e_notifications = scoper.send("#{@notification_type}_notifications").includes(:dynamic_notification_templates)
    agent_and_requester_notification(@e_notifications)
  end

  def update
    if @errors.present?
      flash_msg = @errors.uniq.join("<br>")
      render json: { success: false, msg: flash_msg } and return
    end
    if params[:outdated]
      [:requester, :agent].each do |user|
        if params[user]
          params[:itil_email_notification]["outdated_#{user}_content".to_sym] = true
          @email_notification.update_outdated(user)
        end
      end
    end
    params[:itil_email_notification]['options'] = email_notification_options(params)
    if @email_notification.update(params[:itil_email_notification])
      set_quoted_text_setting
      flash[:notice] = t(:'flash.email_notifications.update.success')
    else
      flash[:notice] = t(:'flash.email_notifications.update.failure')
    end
    render json: { success: true }
  end

  def toggle
    respond_to do |format|
      if @email_notification.update(params[:email_notification])
        format.html {
          render body: "success"
        }
        format.js { :ok }
      else
        format.html { 
          render body: "failure"
        }
        format.js  { :error }
      end
    end
  end

  def edit
    @type = params[:type]
    @ws_specific_email_notifications = Workspace.current.ws_specific_email_notifications_enabled?
    url_check = template_type_from_param
    @default_language = current_account.language 
    collect_language_specific_templates
    #params[:type] is validated as part of validate_params method. Dangerous send false positive
    if @email_notification.send(url_check).nil?
      flash[:error] = "This notification does not exist"
      redirect_to redirect_path
    else
      @agent_hash = {:options => get_agent_options }  
    end
  end

  def get_agent_options
    Workspace.current.agents.includes(:user).collect { |au| [au.user.id, au.user.name] }
  end

  def update_agents
    update_agent = params_decode(params[:email_notification_agents][:notifyagents_data])[@email_notification.id.to_s]
    @email_notification.update(agent_ids: update_agent.present? ? update_agent.map(&:to_i) : [])
    redirect_back(fallback_location: root_path)
  end

  def module_notification
    e_notifications = scoper.send("#{@notification_type}_notifications").includes(:dynamic_notification_templates)
    agent_and_requester_notification(e_notifications)
    render partial: "email_notification_content"
  end

  private

  def accessible_permit_keys
    if action_name.to_sym.eql?(:toggle)
      [:requester_notification, :agent_notification]
    else
      [:requester_subject_template, :requester_template, :agent_subject_template, :agent_template, notification_settings_attributes: [:to_emails, :notify_before, :id]]
    end
  end

  def accessible_except_keys
    [:account_id] if action_name.to_sym.eql?(:update)
  end

  def permit_cname
    if action_name.to_sym.eql?(:update)
      :itil_email_notification
    else
      :email_notification
    end
  end

  def allowed_permit_action?
    [:toggle, :update].include?(action_name.to_sym)
  end

  def validate_business_agent_modules
    return if BUSINESS_AGENT_PERMISSIBLE_MODULES.include?(@notification_type)
    flash.now[:error] = t('email_notifications.page_not_found')
    head :ok, status: 400
  end

  def validate_liquid
    email_notfn = params[nscname]
    user = email_notfn.keys[0].include?("requester") ? "requester" : "agent"
    syntax_rescue(email_notfn["#{user}_subject_template"])
    syntax_rescue(email_notfn["#{user}_template"])
  end

  def scoper
    WorkspaceStrategies::Helpers::EmailNotification.fetch('scoper', Workspace.current)
  end

  def load_email_notification
    @email_notification = scoper.find(params[:id])
  end

  def agent_and_requester_notification(e_notifications)
    visible_to_agent_notifications, visible_to_requester_notifications, @reply_templates, @cc_notifications = [], [], [], []
    @stakeholder_notifications = []

    # In ITSM, all the user notifications are categorized along with ticket notifications, so filtering them.
    # User notifications needs to be separated from tickets and to be shown in a separate tab (module)
    ignorable_notifications = WorkspaceStrategies::Helpers::EmailNotification.fetch('ignorable_user_notifications') if @notification_type == 'ticket'

    e_notifications.each do |notification|
      next if ignorable_notifications&.include?(notification.notification_type)

      visible_to_agent_notifications << notification if notification.visible_to_agent?
      visible_to_requester_notifications << notification if notification.visible_to_requester?
      @reply_templates << notification if notification.reply_template?
      @cc_notifications << notification if notification.cc_notification?
      @stakeholder_notifications << notification if notification.stakeholder_notification?
    end

    show_agent_notifications = WorkspaceStrategies::Helpers::EmailNotification.fetch('show_agent_notifications')
    @agent_notifications = arrange_agent_notifications(visible_to_agent_notifications) if show_agent_notifications
    @user_notifications = arrange_requester_notifications(visible_to_requester_notifications)
    @cc_notifications = ignore_cc_notifications(@cc_notifications)

    @ws_specific_email_notifications = Workspace.current.ws_specific_email_notifications_enabled?

    # TODO: check this in email exec PR
    @workspace_notifications = scoper.workspace_notifications.includes(:dynamic_notification_templates).select { |n| !n.notification_type.eql?(EmailNotification::WORKSPACE_DELETED) } if Workspace.multi_workspace_mode?
  end

  def params_decode(notify_agents)
    ActiveSupport::JSON.decode(notify_agents)
  end

  def itil_feature_or_ticket_module?
    symbolic_notification_type = @notification_type.to_sym
    return true if HELPDESK_CONST.include?(symbolic_notification_type) || symbolic_notification_type == :user
    return true if symbolic_notification_type == :journey && current_account.journeys_enabled?
    if OTHER_CONST.include?(symbolic_notification_type) && !current_account.features_included?(symbolic_notification_type)
      render :template => "/errors/non_covered_feature", :locals => {:feature => symbolic_notification_type}, :layout => false 
    elsif CommonConstants::ITIL_MODULES.include?(symbolic_notification_type) && !Workspace.current.features_included?(:itil_modules)
      render :template => "/errors/non_covered_feature", :locals => {:feature => :itil_modules}, :layout => false 
    end
  end

  def get_supported_languages
    @supported_languages ||= account.features_included?(:dynamic_content) ? current_account.account_additional_settings_from_cache.supported_languages : []
  end

  def validate_params
    return unless TEMPLATES.exclude?(params[:type]) || @email_notification.notification_type.eql?(EmailNotification::WORKSPACE_DELETED)
    redirect_to redirect_path, flash: { error: t('email_notifications.page_not_found') }
  end

  def nscname
    'itil_email_notification'
  end

  def redirect_path
    resource_locator('email_notifications', :index)
  end

  def collect_language_specific_templates
    @language_to_template_map = @email_notification.dynamic_notification_templates.group_by(&:language)
    @language_to_template_map.keys.each do |language|
      @language_to_template_map[language] = @language_to_template_map[language].group_by(&:category)
    end
  end

  def validate_notification_type
    @notification_type = params[:notification_type]
    notification_types = WorkspaceStrategies::Helpers::EmailNotification.fetch('supported_modules')
    unless notification_types.include?((@notification_type || @notification_type.to_s).to_sym)
      validate_blank_notification_type
      @notification_type = Workspace.current.global_workspace? ? 'user' : 'ticket'
    end
    @notification_type = 'ticket' if validate_ws_notification_type(@notification_type)
  end

  def validate_notification_type_msp
    @notification_type = params[:notification_type]
    notification_types = WorkspaceStrategies::Helpers::EmailNotification.fetch('supported_modules')
    return if notification_types.include?((@notification_type || @notification_type.to_s).to_sym)
    validate_blank_notification_type
    @notification_type = 'user'
  end

  def validate_blank_notification_type
    return if @notification_type.blank?
    flash.now[:error] = t('email_notifications.page_not_found')
    @unknown_moduletype = true
  end

  def template_type_from_param
    if (@email_notification.notification_type == EmailNotification::DEFAULT_REPLY_TEMPLATE and params[:type] == "reply_template") || (@email_notification.cc_notification? and params[:type] == "cc_notifications")
      'requester_template'
    else
      params[:type]
    end
  end

  def extract_subject_and_message
    email_notfn = params[:itil_email_notification]
    user = email_notfn.keys[0].include?("requester") ? "requester" : "agent"
    return email_notfn["#{user}_subject_template"], email_notfn["#{user}_template"]
  end

  def validate_notification_content
    subject, message = extract_subject_and_message
    return if !(subject.present? && message.present?)
    is_spam = Email::AntiSpam.template_contains_spam?(subject, message, params[:id])
    (@errors ||= []) << t(:'flash.email_notifications.update.failure') if is_spam
  end

  def email_notification_options(params)
    options = @email_notification.options || {}
    if params[:reminder_checked] || (params[:interval].present? && @notification_type == JOURNEY_NOTIFICATION_TYPE)
      options['reminder'] = params[:interval]
    else
      options.delete('reminder')
    end
    params[:email_approval_checked] ? options['email_approval'] = true : options.delete('email_approval')
    options
  end

  def set_quoted_text_setting
    return unless params.dig(:account, :quoted_text)
    Workspace.current.update_preferences(:remove_quoted_text, !(params[:account][:quoted_text].to_bool))
  end

  def validate_user_email_status
    return if current_user.valid_for_admin_config_updates?
    (@errors ||= []) << t(:'flash.general.unverified_user')
  end

  def validate_ws_notification_type(notification_type)
    return !GLOBAL_NOTIFICATION_TYPE.include?(notification_type.to_sym) if Workspace.current.global_workspace?
    (GLOBAL_NOTIFICATION_TYPE - [:ticket]).include?(notification_type.to_sym) && Workspace.multi_workspace_mode?
  end

  def validate_global_workspace
    return unless Workspace.current.global_workspace?
    return if User.current.privilege?(:manage_email_settings, nil, options: {account_level_access: true}) && Workspace.multi_workspace_mode?
    flash[:error] = I18n.t(:'flash.general.access_denied')
    redirect_back and return
  end

  def validate_restricted_placeholders
    email_subject_type = params[:requester] ? :requester_subject_template : :agent_subject_template
    email_body_type = params[:requester] ? :requester_template : :agent_template
    email_notfn = params[:itil_email_notification]
    restricted_placeholder_supportable_module = true
    subject_validation = validate_placeholders(email_notfn[email_subject_type], params[:notification_type], restricted_placeholder_supportable_module)
    if !subject_validation.is_a?(String)
      body_validation = validate_placeholders(email_notfn[email_body_type], params[:notification_type], restricted_placeholder_supportable_module)
      return unless body_validation
    end
    restricted_fields = subject_validation.is_a?(String) ? subject_validation : body_validation
    flash_msg = t('admin.workflow.restricted_fields_present', restricted_fields: restricted_fields)
    render json: { success: false, msg: flash_msg } and return
  end

  def validate_edit_placeholders
    email_notfn = account.email_notifications.find(params[:id])
    templates = {
      'requester_template' => { subject: email_notfn.requester_subject_template, body: email_notfn.requester_template },
      'agent_template' => { subject: email_notfn.agent_subject_template, body: email_notfn.agent_template },
      'cc_notifications' => { subject: email_notfn.requester_subject_template, body: email_notfn.requester_template },
      'reply_template' => { subject: email_notfn.requester_subject_template, body: email_notfn.requester_template },
      'workspace_notifications' => { subject: email_notfn.agent_subject_template, body: email_notfn.agent_template }
    }
    templates_for_type = templates[params['type']]
    # Validate the subject
    subject_validation = validate_placeholders(templates_for_type[:subject], params[:notification_type])
    # Only validate body if subject is valid
    body_validation = validate_placeholders(templates_for_type[:body], params[:notification_type]) if !subject_validation.is_a?(String)
    @has_restricted_placeholder = (subject_validation.is_a?(String) ? subject_validation : body_validation).present?
  end

  def log_and_store_cname_params
    Rails.logger.info("All params from Email Notifications controller(Itil::EmailNotificationsController) #{params[:itil_email_notification] || params[:email_notification]}")
    key = Redis::RedisKeys.key(:email_notifications_controller_params, action_name)
    BaseRedis.sadd(key, (params[:itil_email_notification] || params[:email_notification])&.keys)
  end
end
