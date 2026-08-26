# encoding: utf-8
class AgentsController < Admin::AdminController
  include AgentsHelper
  helper AgentsHelper
  helper AutocompleteHelper
  include ApiHelperMethods
  include Users::ControllerMethods
  include Gamification::GamificationUtil
  include MemcacheKeys
  include Freshid::V2::HelperMethods
  include StrongParams::User
  include RolesConcern
  include GlobalOnlyModuleValidationConcern
  include Helpdesk::FreshvisualsHelper
  include RolesHelper
  include AgentConstants
  include UserPermissionConcern
  include ::PortalSelector::ControllerMethods

  skip_before_action :check_account_state, only: :destroy
  skip_before_action :check_privilege, :verify_authenticity_token, only: [:info_for_node, :save_freshchat_restore_id, :edit]
  skip_before_action :check_session, except: [:cancel, :edit, :clone, :update, :delete_logo, :delete_favicon, :show, :reactivate, :update_scoreboard_level]

  around_replica_for(actions: %i[assigned_to_count unresolved_filter])
  
  before_action(only: :reset_password) { access_denied if current_account.freshid_enabled? }
  before_action :check_export_privilege, only: [:export_csv]
  before_action :load_object, only: [:update, :destroy, :restore, :edit, :clone, :reset_password, :convert_to_contact, :reactivate, :update_scoreboard_level]
  before_action :load_roles, :load_groups, only: [:new, :create, :show, :edit, :clone, :update, :reactivate]
  before_action :check_demo_site, only: [:destroy, :update, :create, :reactivate]
  before_action :load_agent , only: [:assigned_to_count, :unresolved_filter, :forget, :toggle_opt_out_of_analytics]
  before_action :restrict_current_user, only: [:clone, :edit, :update, :destroy, :convert_to_contact, :reset_password, :toggle_opt_out_of_analytics, :forget, :update_scoreboard_level]
  before_action :validate_agent_and_contact_privilege, only: [:convert_to_contact]
  before_action :check_current_user, only: [ :destroy, :convert_to_contact, :reset_password, :reactivate]
  before_action :check_agent_limit, only:  [:restore, :create], unless: -> { business_team_addon_agent? }
  before_action :check_business_agent_limit, only: [:create, :update, :reactivate], if: -> { business_team_addon_agent? }
  before_action :set_required_fields, :set_validatable_custom_fields, only: [:create, :update]
  before_action :check_agent_limit_on_update, only: [:update], unless: -> { business_team_addon_agent? }
  before_action :validate_params, only: [:update]
  before_action :set_selected_tab
  before_action :set_native_mobile, only: :show
  before_action :can_toggle_availability, only: :toggle_availability
  before_action :sanitize_agent_type, only: [:create, :update]
  before_action :sanitize_workload_configs, only: [:create, :update], if: -> { Account.current.route_iq_enabled? }
  before_action :access_denied, only: [:destroy, :reactivate], if: :api_call?
  before_action :check_deactive_agent?, only: :destroy
  before_action :only_group_leader?, only: [:destroy, :convert_to_contact, :forget], if: -> { Account.current.secret_groups_enabled? }

  before_action :only_workspace_gatekeeper?, only: [:destroy, :convert_to_contact, :forget]
  before_action :user_can_reactivate_agent?, :check_active_agent?, only: :reactivate
  #Added fetch_agents as a before action like requesters controller to avoid multiple handling in ApiHelper#convert_query_to_conditions
  before_action :fetch_agents, only: :index
  before_action :esm_redirect_handler, only: [:new, :edit, :clone]
  before_action :remove_occasional, only: [:create, :update], if: -> { Account.current.business_agent_type_addon? }
  # before_action :report_transfer_params, only: [:convert_to_contact, :destroy, :forget] #moved to user update sobj
  before_action :validate_board_level, only: :update_scoreboard_level
  before_action :validate_url_params, only: :fields
  before_action :load_editable_contact_fields, unless: -> { Account.current.old_sandbox? }
  before_action :remove_non_editable_fields, only: [:create, :update], unless: -> { Account.current.old_sandbox? }
  before_action :validate_location_id, only: [:create, :update]
  before_action :validate_agent_privilege, only: [:create, :update], if: -> { Account.current.itsm_agent_availability? }
  def index  
    params[:order_type] = params[:order_type].blank? ? 'ASC' : params[:order_type]
    @order_by = params[:order]
    @order_type = params[:order_type]
    respond_to do |format|
      format.html #index.html.erb
      format.js do
        render 'index', :formats => [:rjs] 
      end
      format.xml  { render xml:  @agents.to_xml }
      format.json  { render json: @agents.preload(user: :flexifield).to_json({ except: [:license_type] }) }
    end
  end

  def show
    @agent = current_account.all_agents_excluding_fw_support.find(params[:id])
    respond_to do |format|
      format.html do
        @user = @agent.user
        @recent_unresolved_tickets = current_account.tickets.permissible(current_user).assigned_to(@user).unresolved.visible.newest(10)
        total_user_tickets = current_account.tickets.permissible(current_user).requester_active(@user).visible #wont hit a query here
        @user_tickets = total_user_tickets.newest(10).includes([:ticket_states,:ticket_status,:responder,:requester])
        @total_user_tickets_size =  @recent_unresolved_tickets.length + @user_tickets.length
      end
      format.xml  { render :xml => @agent.to_xml }
      format.json { render :json => @agent.as_json }
      format.nmobile { render :json => @agent.user.to_mob_json }
    end
  end

  def new    
    @agent      = current_account.agents.new       
    @agent.user = User.new
    @agent.user.avatar = Helpdesk::Attachment.new
    @agent.user.time_zone = current_account.time_zone
    @agent.user.language = current_portal.language
    @agent.user.business_calendar_id = current_account.default_business_calendar.id if Account.current.workload_management_enabled?
    @business_calendars = current_account.business_calendar
    @agent.user.work_schedule_id = current_account.default_work_schedule.id if Account.current.work_schedule_enabled?
    @work_schedules = current_account.work_schedules
    @scoreboard_levels = current_account.scoreboard_levels.order(points: :asc)
    respond_to_handler
  end

  def edit    
    #@agent.signature_html ||= @agent.signature_value
    @departments_as_head = @user.departments_as_head.ids
    respond_to_handler
  end

  def clone
    @agent.user.assign_attributes({first_name: nil, last_name: nil, phone: nil, mobile: nil, email: nil, address: nil, description: nil})
    @agent.signature_html = nil
    @cloned_user = User.new
    @cloned_user.build_avatar
    respond_to_handler
  end

  def toggle_availability
    @agent.available = get_toggle_value(params.dig(:value))
    @agent.active_since = Time.now.utc
    @agent.save
    respond_to do |format|
      format.html { head :ok }
      format.json  { render :json => {} }
    end    
  end

  # toggle_shortcuts, toggle_accessibility actions
  TOGGLE_ACTION_VS_PREFERENCE.each do |toggle_action, toggle_preference|
    define_method toggle_action do
      @agent = scoper.find(params[:id])
      @agent.update_attribute(toggle_preference, !@agent.send("#{toggle_preference}?"))
      render json: { toggle_preference => @agent.send("#{toggle_preference}?") }
    end
  end

  def create
    agent_params = params[nscname].except(:work_schedule_id, :business_calendar_id, :group_list, :observer_list)
    @agent = current_account.agents.new(agent_params)
    agent_params[:approval_mapping_hash] = @approval_accessor
    if Account.current.workload_management_enabled?
      agent_params[:business_calendar_id] = params.dig(:agent, :business_calendar_id) if params.dig(:agent, :business_calendar_id).present?
      agent_params[:work_schedule_id] = params.dig(:agent, :work_schedule_id) if params.dig(:agent, :work_schedule_id).present?
    end
    params[:user][:workspace_users_attributes] = { workspace_id: params.dig(:user, :belongs_to_workspace_ids) } if params.dig(:user, :belongs_to_workspace_ids).present?
    user_sobj = UserCreateService.new({user_params: params[:user],
                                       agent_params: agent_params,
                                       portal_selection: current_portal_selection,
                                       options: { required_fields: @user.required_fields.dig(:fields), validatable_custom_fields: @user.validatable_custom_fields.dig(:fields) }
                })
    @user = user_sobj.call
    if @user
      @agent = @user.agent
      if @agent
         cloned_agent = scoper.where(id: params[:cloned_agent_id]).first
         @agent.clone_esm_groups_roles(cloned_agent) if cloned_agent
         flash[:notice] = "#{t(:'flash.agents.create.success')} #{t(:'flash.agents.activation_email_sent', email: @user.email)}"
         return render json: { success: status, agent_id: @agent.id }
      else
        return api_responder(false, @agent)
        render action: :new
      end
    else
      @user = user_sobj.user
      check_email_exist
      @agent.user = @user
      @scoreboard_levels = current_account.scoreboard_levels.order(points: :asc)
      return api_responder(false, @user)
    end    
  end
  
  def create_multiple_items
    @agent_emails = params[:agents_invite_email][0..9] # temp fix to avoid creating too many (in thousands) agents
    #https://rpm.newrelic.com/accounts/485171/applications/2323266/transactions#id=5b22436f6e74726f6c6c65722f6167656e74732f6372656174655f6d756c7469706c655f6974656d73222c22225d&app_trace_id=42a100-ff19bfd7-e16e-11e5-a790-f8bc124256a0

    @responseObj = {}
    if current_account.can_add_agents?(@agent_emails.length)
      @existing_users = [];
      @new_users = [];
      @agent_emails.each do |agent_email|
        next if agent_email.blank?
        user_hash = {
          email: agent_email,
          helpdesk_agent: true,
          user_roles_attributes: [{role_id: current_account.roles.agent_role.id, scope: 0, group_id: nil}]
        }
        @user = UserCreateService.new({user_params: user_hash, portal_selection: current_portal_selection}).call
        if @user
          @new_users << @user
        # Has no use in getting started
        # else
        #   check_email_exist
        #   @existing_users << @existing_user 
        end
      end      
            
      @responseObj[:reached_limit] = false
      @responseObj[:status] = true
    else      
      @responseObj[:reached_limit] = true
      @responseObj[:status] = false
    end 
    if request.xhr?
      render json: @responseObj
    end             
  end
  
  def update
    @departments_as_head = @user.departments_as_head.pluck(:id)
    # Assign params as empty hash when not passed to handle errors for Rails 5 rspecs, since in rails 5 rspec empty args will not passed
    params[:agent] ||= {}
    @agent.occasional = params[:agent][:occasional]
    @agent.business_calendar_id = params[:agent][:business_calendar_id]
    @agent.scoreboard_level_id = params[:agent][:scoreboard_level_id] if gamification_feature?(current_account)
    begin
      ActiveRecord::Base.transaction do
        can_update_freshid_fields = current_account.freshid_org_v2_enabled? && !@user.deleted?
        raise if can_update_freshid_fields && !validate_freshid_fields(params[:user])
        params[:user].delete(:image_avatar_data) if @user.deleted?
        user_sobj = UserUpdateService.new({ user_params: params[:user].deep_symbolize_keys,
                                            user_id: @agent.user_id,
                                            portal_selection: current_portal_selection,
                                            options: { required_fields: @user.required_fields.dig(:fields), validatable_custom_fields: @user.validatable_custom_fields.dig(:fields) }
                                          })
        @user = user_sobj.user
        raise unless user_sobj.call
        @user.reload
        params[nscname] = permit_hash(params[nscname].except(:group_list, :observer_list))
        @agent = @user.agent
        @agent.approval_mapping_hash = @approval_accessor
        @agent.update!(params[nscname])
        success_message = t(:'flash.agents.edit.success')
        success_message += " #{ t(:'flash.agents.activation_email_sent', email: @user.email)}" unless params.dig(:user, :email) == @user.email
        flash[:notice] = success_message
      end
      return api_responder(true)
    rescue
      if @user.errors.present?
        check_email_exist
        @agent.user = @user
        result = { errors: @user.errors.full_messages }
        return api_responder(false, @user)
        respond_to do |format|
          format.html { render action: :edit }
          format.json { render json: result.to_json, status: :bad_request }
          format.xml { render xml: result.to_xml, status: :bad_request }
        end
      elsif @agent.errors.present?
        result = { errors: @agent.errors.full_messages }
        return api_responder(false, @agent)
        respond_to do |format|
          format.html { render action: :edit }
          format.json { render json: result.to_json, status: :bad_request }
          format.xml { render xml: result.to_xml, status: :bad_request }
        end
      end
    end
  end

  def convert_to_contact
    user = @agent.user
    opts = {
      report_transfer_params: report_transfer_params
    }
    if user.make_customer(opts)
      flash[:notice] = CustomTranslate.by_strategy('flash.agents.to_contact')
      redirect_to WorkspaceStrategies::Helpers::Agent.fetch('redirection_url', user, itil_requester_path(user))
      return
    end

    flash[:notice] = flash_content('to_contact_failed')
    check_password_policy_error(user)
    redirect_back(fallback_location: root_path)
  end

  def assigned_to_count
    @item_counts = {"ticket" => I18n.t('flash.agents.ticket',:count => @agent.tickets.visible.unresolved.count)}
    if current_account.features_included?(:itil_modules)
      ["problem","change","release"].each do |a| 
        @item_counts[a] = I18n.t("flash.agents.#{a}",:count => @agent.send("#{(a == "change" ? "itil_change" : a)}s").visible.unresolved.count)
      end
    end
    respond_to do |format|
      format.json do
        render :json => @item_counts
      end
    end
  end

  def unresolved_filter
    filter_data = {}
    itil_page = params[:tab][:itil_page]
    status_values = "0".freeze
    condition = "responder_id".freeze
    filter_name = "all_tickets".freeze
    redis_key = "HELPDESK_TICKET_FILTERS".freeze
    unless itil_page == "ticket".freeze
      status_values = Itil::Status.unresolved_statuses(Account.current,itil_page).join(",")
      condition = "owner_id".freeze
      filter_name = "all".freeze
      redis_key = "ITIL_#{itil_page.upcase}_FILTERS".freeze
    end
    filter_data["data_hash"] = [{"condition"=> condition,"operator"=> "is_in","ff_name"=>"default", "value" =>"#{@agent.user_id}"},
        {"condition"=>"status", "operator"=>"is_in", "ff_name"=>"default", "value"=>status_values}].to_json
    filter_data["unsaved_view"] = true
    filter_data["filter_name"] = filter_name
    session_id = session[:session_id]
    set_tickets_redis_key("#{redis_key}:#{current_account.id}:#{current_user.id}:#{session_id}", filter_data.to_json, 3600)
    redirect_to get_redirect_url(itil_page.to_sym)
  end

  #Agent deactivation start here
  def destroy
    user = @agent.user
    if user.deactivate_agent!(report_transfer_params: report_transfer_params)
      flash[:notice] = CustomTranslate.by_strategy('flash.general.deactivation.success', human_name: CustomTranslate.module_name('agent'))
    else
      flash[:warning] = t(:'flash.general.deactivation.failure', human_name: CustomTranslate.module_name('agent'))
      Rails.logger.info user.errors.full_messages
    end
    redirect_back(fallback_location: root_path)
  end

  #Agent reactivation start here
  def reactivate
    user = @agent.user
    if user.reactivate_agent!(current_portal)
      flash[:notice] = CustomTranslate.by_strategy('user.agent_deactivation.reactivate.success', human_name: CustomTranslate.module_name('agent'))
      redirect_to edit_agent_path(@agent)
    else
      error_message = user.errors.messages[:copilot_limit_breached].first
      flash[:warning] = error_message || t('user.agent_deactivation.reactivate.failure', human_name: CustomTranslate.module_name('agent'))
      redirect_back(fallback_location: root_path)
    end
  end

  def reset_password
    if @agent.user.active? && !@agent.user.blocked?
      @agent.user.reset_agent_password(current_portal)
      flash[:notice] = t(:'flash.password_resets.email.reset', requester: h(@agent.user.email))
    else
      flash[:warning] = t(:'flash.password_resets.email.block_user', requester: h(@agent.user.email))
    end
    redirect_back(fallback_location: root_path)
  end

  def info_for_node
    key = %{#{NodeConfig["rest_secret_key"]}#{current_account.id}#{params[:user_id]}}
    hash = Digest::MD5.hexdigest(key)
      
    if hash == params[:hash]
      agent = current_account.agents.find_by(user_id: params[:user_id])
      #when autorefresh is implemented in freshservice, return value of ticket_permission needs to be modified.
      agent_detail = { :ticket_permission => agent.ticket_permission, 
                       :group_ids => agent.agent_groups.map(&:group_id) }
       render :json => agent_detail
    else 
      render :json => {
        :error => "Access denied!"
      }
    end
  end

  def export_csv
    if valid_export_params?
      portal_url = main_portal? ? current_account.host : current_portal.portal_url
      portal_url = WorkspaceStrategies::Helpers::Agent.fetch('portal_url_for_export', portal_url, current_user)
      export_params = { csv_hash: params[:export_fields], current_user_id: current_user.id, portal_url: portal_url, all_agents: params[:all_agents]&.to_bool, client_ip: Thread.current[:client_ip] }
      SidekiqWorker.enqueue(ExportAgents, export_params)
      flash[:info] = t('agent.export_successful')
    else
      flash[:warning] ||= t('agent.invalid_export_params')
    end
    redirect_back(fallback_location: root_path)
 end

  def forget
    user = @agent.user
    if user.id == current_user.id
      flash[:warning] = I18n.t('user.privacy.forget_failed')
      redirect_back(fallback_location: root_path)
      return
    end
    user_name = user.name
    if user.make_customer(via_forgot: true, report_transfer_params: report_transfer_params) and user.forget(agent: true)
      flash[:notice] = CustomTranslate.by_strategy("user.privacy.forget_flash", username: user_name)
      redirect_to agents_path
      return
    end

    flash[:warning] = I18n.t('user.privacy.forget_failed')
    check_password_policy_error(user)
    redirect_back(fallback_location: root_path)
  end

  def toggle_opt_out_of_analytics
    user = @agent.user
    if user.toggle_opt_out_of_analytics
      if user.analytics_disabled?
        flash[:notice] = I18n.t("user.privacy.opt_out_of_analytics_flash")
      else
        flash[:notice] = I18n.t("user.privacy.opt_in_for_analytics_flash")
      end
      redirect_to agent_path(@agent)
      return
    end

    flash[:warning] = I18n.t('user.privacy.opt_out_of_analytics_failed')
    check_password_policy_error(user)
    redirect_back(fallback_location: root_path)
  end

  def save_freshchat_restore_id
    agent = current_user.agent
    freshchat_restore_status = agent.user.update_columns(text_uc01: agent.user.text_uc01.deep_merge(agent_preferences: { freshchat_restore_id: params[:restore_id] }))
    render json: { :freshchat_restore_id => freshchat_restore_status }
  end  

  def fields
    if current_account.old_sandbox?
      agent_fields = generate_field_hash(Agent::AGENT_FIELDS_FOR_ALL)
      agent_fields.concat(generate_field_hash(Agent::AGENT_TIME_ZONE)) if current_account.features_included?(:multi_timezone)
      agent_fields.concat(generate_field_hash(Agent::AGENT_TIME_FORMAT))
      agent_fields.concat(generate_field_hash(Agent::AGENT_LANGUAGE)) if current_account.features_included?(:multi_language)
      agent_fields.concat(generate_field_hash(Agent::AGENT_GAMIFICATION)) if current_account.has_features?([:gamification, :gamification_enable])
      agent_fields.concat(generate_field_hash(Agent::AGENT_DESCRIPTION))
      agent_fields.concat(generate_field_hash(Agent::AGENT_VIP_FIELD))
      agent_fields.concat(construct_custom_field_mapping(current_account.contact_form.custom_fields))
      merge_field_options(agent_fields)
      render json: { fields: agent_fields, meta: { next_position: current_account.contact_form.contact_fields.last.position } }
    else
      agent_fields = generate_field_hash(current_account.contact_form.all_default_contact_fields)
      agent_fields.concat(construct_custom_field_mapping(current_account.contact_form.custom_fields))
      merge_field_options(agent_fields)
      response_hash = { fields: agent_fields, meta: { next_position: current_account.contact_form.all_contact_fields.last.position }}
      if @include_validation.include_array&.include?('user_field_groups')
        field_groups = current_account.user_field_groups_from_cache
        response_hash[:user_field_groups] = JSON.parse(UserFieldGroupBlueprint.render(field_groups, view: :private_api))
      end
      render json: response_hash
    end
  end

  def update_scoreboard_level
    ws_privilege = @agent.workspace_privileges.find_by(workspace_id: params[:workspace_id])
    if ws_privilege.update({scoreboard_level_id: params[:scoreboard_level_id]})
      response_data = { success: true }
    else
      response_data = { success: false }
    end
    render json: response_data
  end

 protected
 
  def scoper
    current_account.all_agents
  end

  def nscname
    @nscname ||= controller_path.gsub('/', '_').singularize
  end

  def allowed_permit_action?
    [:create, :update, :clone, :create_multiple_items].include?(action_name.to_sym)
  end

  def accessible_permit_keys
    super | [:belongs_to_workspace_ids, :helpdesk_agent, :agents_invite_email, :work_schedule_id, role_ids: []]
  end

  def remove_non_editable_fields
    non_editable_field_names = User.current.non_editable_contact_field_names
    params['user']['custom_field'].extract! *non_editable_field_names if params['user']['custom_field']
    params['user'].extract! *non_editable_field_names
  end

  def payload_invalid?
    user_params = params[permit_cname]
    agent_params = params[nscname]
    invalid_cases = [
      user_params.present? && !user_params.is_a?(ActionController::Parameters),
      agent_params.present? && !agent_params.is_a?(ActionController::Parameters),
      action_name.in?(%w[create update]) && user_params.nil? && agent_params.nil?
    ]
    invalid_cases.any?
  end

  def permit_params
    return render json: { error: "Invalid agent payload" }, status: :bad_request if payload_invalid?
    params[permit_cname] = params[permit_cname]&.permit(*accessible_permit_keys) # for user field
    params[nscname] = params[nscname]&.except(:member_list)&.permit(*agent_permit_keys) # for agent field
  end

  def check_email_exist
    if Array.wrap(@user.errors.messages[:"primary_email.email"]).include? "has already been taken"
      @existing_user = current_account.user_emails.user_for_email(params[:user][:email])
    end
  end
  
  def check_agent_limit
    return unless current_account.check_agent_limit
    return unless (@agent && !@agent.occasional?) || (params[:agent] && params[:agent][:occasional] != "true")
    flash[:notice] = t('maximum_agents_msg')
    redirect_back(fallback_location: root_path)
  end

  def check_agent_limit_on_update
    return unless params[:agent] && (@agent.occasional? || converted_to_it_agent?) && current_account.check_agent_limit
    params[:agent][:occasional] = true
  end

  def check_business_agent_limit
    return unless business_team_addon_agent?
    return unless current_account.check_agent_limit(nil, Agent::LICENSE_TYPE_REVERSE_MAPPING_STR_VALUES['business'])
    flash[:notice] = t('maximum_business_agents_msg')
    redirect_back(fallback_location: root_path)
  end

  def converted_to_it_agent?
    return false unless @agent
    license_type = params.dig(:agent, :license_type)
    @agent.license_type == 'business_agent' && Agent.license_types[:it_agent].to_s == license_type&.to_s
  end

  def set_selected_tab
    @selected_tab = :admin
  end
  
  def restrict_current_user
    unless can_edit?(@agent)
      error_responder(t(:'flash.agents.restricted_error_msg'), 'forbidden')
    end    
  end
    
  def check_current_user
    if(current_user == @agent.user)
      flash[:notice] = t(:'flash.agents.edit.not_allowed')
      redirect_back(fallback_location: root_path)
    end
  end

private

  def check_export_privilege
    access_denied unless current_user.privilege?(:export_agents, options: {account_level_access: true})
  end

  def report_transfer_params
    { to_user_id: params[:to_user_id], report_count_failed: params[:report_count_failed] }
  end

  def business_team_addon_agent?
    return false if Account.current.esm_cloud_type?
    license_type = params.dig(:agent, :license_type)
    if @agent.nil?
      Agent.license_types[:business_agent].to_s == license_type&.to_s
    elsif @agent.deactivated?
      @agent.business_agent?
    else
      @agent.license_type == 'it_agent' && (license_type.to_s == Agent.license_types[:business_agent].to_s)
    end
  end

  def remove_occasional
    return unless business_team_addon_agent?
    params[:agent][:occasional] = false
  end

  def fetch_current_workspace
    @current_workspace ||= begin
      current_account.global_workspace_from_cache
    end
  end

  def permissible(workspace_id, permissible_workspace_ids)
    return super unless [:index].include?(action)
    return permissible_workspace_ids.present? if workspace_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    permissible_workspace_ids.include?(workspace_id)
  end

  def sanitize_agent_type
    params[:agent][:license_type] = params[:agent][:license_type]&.to_i || Agent.license_types[:it_agent]
  end

  def sanitize_workload_configs
    return if params[:user][:workload_configs_attributes].blank?
    params[:user][:workload_configs_attributes] = params[:user][:workload_configs_attributes].values
  end

  def check_deactive_agent?
    if @agent.deactivated_agent?
      flash[:warning] = t(:'js_translations.deactivation.already_deactive')
      redirect_back(fallback_location: root_path)
    end
  end

  def check_active_agent?
    unless @agent.deactivated_agent?
      flash[:warning] = t(:'js_translations.deactivation.already_active')
      redirect_back(fallback_location: root_path)
    end
  end

  def user_can_reactivate_agent?
    unless current_user.can_edit_deleted_agent?(@agent)
      error_responder(t(:'flash.agents.edit.not_allowed'), 'forbidden')
    end    
  end

  def set_required_fields
    @user ||= current_account.users.new
    @user.required_fields = { fields: current_user.editable_admin_required_contact_fields,
                              error_label: :label }
  end

  def set_validatable_custom_fields
    @user ||= current_account.users.new
    @user.validatable_custom_fields = { fields: current_user.editable_custom_contact_fields,
                                        error_label: :label }
  end

  def load_object
    load_agent
    @scoreboard_levels = current_account.scoreboard_levels.level_up_for @agent.level
    @business_calendars = current_account.business_calendar if Account.current.workload_management_enabled?
    @work_schedules = current_account.work_schedules if Account.current.work_schedule_enabled?
  end

  def valid_export_params?
    ( params[:export_fields].values - agent_export_allowed_fields.map{ |cf_fld| cf_fld[:name] } ).blank?
  end

  def check_password_policy_error(user)
    if user.errors.any? && user.errors.full_messages.detect{|s| s.include?("Password")}
       flash[:notice] << ": #{t(:'reset_password_for_agent')}"
    end
  end

  def check_demo_site
    if AppConfig[:demo_site][Rails.env] == current_account.full_domain
      error_responder(t(:'flash.not_allowed_in_demo_site'), 'forbidden')
    end
  end


  def validate_scoreboard_level
    #validating Score board level ids
    params[:agent].delete(:scoreboard_level_id) unless @scoreboard_levels.map(&:id).include?(params[:agent][:scoreboard_level_id].to_i)
  end

  def load_groups
    @groups = current_account.groups_from_cache
    ActiveRecord::Associations::Preloader.new(records: Array(@groups), associations: [:agents]).call
  end

  def format_api_params
    #if not specified in API request, updated as null
    params[:agent][:occasional] ||= @agent.occasional
    params[:agent][:scoreboard_level_id] ||= @agent.scoreboard_level_id
    #conforming API params to html params
    params[:user] = params[:user] || params[:agent][:user] || {}
    params[:agent].delete(:user)
  end
 
  def clean_params
    params[:agent].extract!(:user_id, :available, :active_since) # should we expose "available" ?
    params[:user].extract!(:helpdesk_agent, :deleted, :active)
  end

  def validate_params
    if params[:agent]
      validate_scoreboard_level
      format_api_params
      clean_params
    end
  end

  def can_toggle_availability
    @agent = current_account.agents.find_by(user_id: params[:id])
    unless (current_user.id == @agent.try(:user_id) || current_user.privilege?(:manage_agent_availability))
      error_responder(t(:'flash.agents.edit.not_allowed'), 'forbidden')
    end
  end

  def error_responder error_message, status
    error = {:errors => {:message=> error_message } }
    respond_to do |format|
        format.html { 
          if !request.env["HTTP_REFERER"].nil?
             flash[:error] = error_message
             redirect_back(fallback_location: root_path)
          else
            render :json => {:error => error_message}, :status => status.to_sym
          end                
        }
        format.any(:xml, :json) {render request.format.to_sym => error, :status => status.to_sym}
    end
  end

  def get_redirect_url(name)
    case name
      when :ticket
        helpdesk_tickets_path
      else
        send("itil_#{name}s_path")
    end
  end

  def flash_content(msg)
    msp_content_change(:"flash.agents.#{msg}")
  end
  
  def load_agent
    @agent = scoper.find(params[:id])
    @user = @agent.user
  end

  def generate_field_hash(fld_hash)
    msp_enabled = Account.current.features_included?(:msp_plugin)
	  if current_account.old_sandbox?
	    fld_hash.map do |fld_name, field_prop|
	      field_label = (msp_enabled && (fld_name == :department || fld_name == :department_head)) ? field_prop[:label] + '_msp' : field_prop[:label]
        field_label = I18n.t(field_label)
	      common_attributes(fld_name, field_prop, field_label)
	    end
	  else
	    fld_hash = construct_default_field_mapping(fld_hash)
	    fld_hash.map do |field|
        field_label = determine_field_label(field, msp_enabled)
	      common_attributes(field[:name], field, field_label).merge(
	        id: field[:id],
	        position: field[:position],
	        user_field_group_id: field[:user_field_group_id],
	        type: field[:type]
	      )
	    end
	  end
	end

  def common_attributes(name, props, label)
	  {
	    name: name,
	    dom_type: props[:dom_type],
	    label: label,
	    field_type: props[:field_type],
	    type: props[:field_type],
	    type_as_token: name,
	    required_for_admin: Agent::AGENT_MANDATORY_FIELDS.include?(name),
	    editable_by_admin: Agent::AGENT_FRESHID_FIELDS.exclude?(name),
	    account_id: current_account.id,
	    deleted: false,
	    visible_in_agent_portal: true,
	    editable_in_agent_portal: Agent::AGENT_NON_EDITABLE_FIELDS.exclude?(name),
	    required_in_agent_portal: Agent::AGENT_PROFILE_MANDATORY_FIELDS.include?(name),
	    editable: false,
	    agent_default_field: true
	  }
  end

  def determine_field_label(field, msp_enabled)
    if msp_enabled && %w(department department_head).include?(field[:name])
      I18n.t("user.#{field[:name]}_msp")
    else
      field[:label]
    end
  end

  def construct_custom_field_mapping fields
    fields.map do |field|
      fld = field.as_json({ methods: [:dom_type, :admin_choices, :action, :type, :type_as_token, :editable]})
      fld = current_account.old_sandbox? ? fld.values.first.except('user_field_group_id') : fld.values.first
      fld.merge!(agent_default_field: false)
    end
  end

  def construct_default_field_mapping(fields)
    fields.sort_by { |field| Agent::DEFAULT_FIELDS_ORDERING.index(field[:name]) || Float::INFINITY }.map do |field|
      fld = field.as_json({ methods: [:dom_type, :admin_choices, :action, :type, :type_as_token, :editable]})
      fld.values.first.symbolize_keys
    end
  end

  def merge_field_options fields
     fields.map do |field|
      field_options = {
        required_for_admin: field[:required_for_admin],
        required_in_agent_portal: field[:required_in_agent_portal],
        visible_in_agent_portal: field[:visible_in_agent_portal],
        editable_in_agent_portal: field[:editable_in_agent_portal],
        editable_by_admin: field[:editable_by_admin],
        agent_field: true
      }
      field_options[:freshid_field] = field[:name].in?(ContactForm::freshid_fields_constant) unless current_account.old_sandbox?
      field[:field_options] = field_options.to_json
      field
    end
  end

  def build_agent_groups_attributes
    return unless params[:agent] && params[:agent][:group_list]
    group_list_hash = []
    observer_list_arr = (params[:agent][:observer_list].try(:split, ",").try(:map,&:to_i) || [])
    @group_list_arr = params[:agent][:group_list]
    existing_agent_groups = @agent.present? ? @agent.groups.select("agent_groups.id, agent_groups.group_id").index_by(&:group_id) : {}
    if account.secret_groups_enabled? && account.groups.approval_required_restricted.present?
      approval_required_groups = account.groups.approval_required_restricted.where(id: @group_list_arr ).map(&:id)
      pending_approvals = @agent.present? ? account.approval_module_mappings.agent_actions.requested.where(actionable_data: @agent.user_id).map(&:actionable_id) : []
      if approval_required_groups.present? || pending_approvals.present?
        new_agent_groups = approval_required_groups - existing_agent_groups.keys - pending_approvals
        new_observers = new_agent_groups & observer_list_arr
        new_members = new_agent_groups - new_observers
        @approval_accessor = {}
        @approval_accessor[:member_addition] = new_members
        @approval_accessor[:observer_addition] = new_observers
        @approval_accessor[:cancellation] = pending_approvals - approval_required_groups
        @group_list_arr = @group_list_arr - new_agent_groups - pending_approvals
      end
    end
    @group_list_arr.each do |group_id|
      group_roles = []
      if current_account.advanced_access_control_enabled? && @user_role_arr.present?
        role_ids = @user_role_arr.select { |user_role| user_role["operator"] == User::SCOPE_MAPPING_BY_TOKEN["specified_groups"].to_s && user_role["value"].include?(group_id.to_s) }.map { |h| h["name"] }
        group_roles = @roles.where(id: role_ids)
      end
      group_list_hash << { id: existing_agent_groups[group_id].try(:id), group_id: group_id,
        observer: current_account.agent_assignability_enabled? && observer_list_arr.include?(group_id),
        privileges: union_privileges(group_roles).to_s }
    end
    only_leader_groups = (@agent && current_account.secret_groups_enabled?) ? @agent.only_leader_groups.map(&:id) : []
    excluded_agent_groups = existing_agent_groups.except(*(@group_list_arr | only_leader_groups))
    excluded_agent_groups.values.each do |agent_group|
      group_list_hash << { id: agent_group.id, _destroy: 1}
    end
    params[:agent][:agent_groups_attributes] = group_list_hash

    params[:agent].reject! { |k| ["group_list","observer_list"].freeze.include?(k) }
  end

  # rubocop:disable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
  def build_user_role_attributes
    user_role_hash = []
    return unless params[:user][:role_ids]
    existing_user_roles = (@user.present? ? @user.user_roles.includes(:role) : [{}]).to_a
    @user_role_arr.each do |role_hash|
      if current_account.advanced_access_control_enabled? && role_hash["value"].present?
        group_id_arr = role_hash["value"].is_a?(Array) ? role_hash["value"] : role_hash["value"].split(',')
        group_id_arr.each do |group_id|
          next unless group_id.to_i.in?(@group_list_arr)
          next if existing_user_roles.reject! { |user_role| user_role.role_id == role_hash["name"].to_i && user_role.scope == role_hash["operator"].to_i && user_role.group_id == group_id.to_i }
          user_role_hash << { role_id: role_hash["name"], scope: role_hash["operator"], group_id: group_id }
        end
      else
        next if existing_user_roles.reject! { |user_role| user_role.role_id == role_hash["name"].to_i && user_role.scope == role_hash["operator"].to_i && user_role.group_id == role_hash["value"] }
        user_role_hash << { role_id: role_hash["name"], scope: role_hash["operator"], group_id: nil}
      end
    end
    existing_user_roles.each do |user_role|
     RoleAssignmentService::Delete.new({user_role_obj: user_role, user_obj: @user}).call
    end
    params[:user][:user_roles_attributes] = user_role_hash
    params[:user].delete(:role_ids)
  end
  # rubocop:enable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity

  def union_privileges(roles)
    all_privileges = roles.map { |r| r.privileges.to_i }.inject(0, :|)
    exclude_unaccessible_privileges(all_privileges, @user)
  end

  def fetch_agents
    unless params[:query].blank?
      # for using query string in api calls
      @agents = scoper.with_conditions(convert_query_to_conditions(params[:query])).where.not(agent_type: 'fs_support')
    else
      @agents = scoper.filter_records(params, current_agent_order, current_agent_order_type).where.not(agent_type: 'fs_support')
    end
  end

  def only_group_leader?
    redirect_back(fallback_location: root_path) if @agent.only_leader_groups.present?
  end

  def only_workspace_gatekeeper?
    redirect_back if @agent.only_gatekeeper_workspaces.present?
  end

  def esm_redirect_handler
    return redirect_to({ action: (params[:action].eql?('edit') ? 'show' : 'index') }) if !params[:version]&.eql?('sidemodal')
  end

  def api_responder(status, object = nil)
    render json: { success: status, message: object ? object.errors.full_messages.map { |msg| RailsFullSanitizer.sanitize(msg) }.join("<br/>") : ''}
  end

  def respond_to_handler
    respond_to do |format|
      if params[:version]&.eql?('sidemodal')
        format.html { render(partial: 'agent_form_sidemodal') }
      else
        format.html
      end
      format.xml  { render xml: @agent } if params[:action] != 'clone'
    end
  end

  def validate_agent_privilege
    return unless params.dig(:user, :work_schedule_id).present? || params.dig(:user, :workload_configs_attributes).present?

    agent_privilege_delegator = AgentPrivilegeDelegator.new(params[:user], current_user)

    return if agent_privilege_delegator.valid?

    result = { errors: agent_privilege_delegator.errors.full_messages }

    respond_to do |format|
      format.json { render json: result.to_json, status: :forbidden }
      format.xml { render xml: result.to_xml, status: :forbidden }
    end
  end

  def validate_board_level
    params.permit(*%w(scoreboard_level_id workspace_id id))
  end

  def validate_url_params
    allowed_include = ::AgentConstants::ALLOWED_INCLUDE_PARAMS
    @include_validation = ApiIncludeValidation.new(params, allowed_include)
    return if @include_validation.valid?
    result = { errors: @include_validation.errors.full_messages }
    respond_to do |format|
      format.json { render json: result.to_json, status: :bad_request }
      format.xml { render xml: result.to_xml, status: :bad_request }
    end
  end

  def get_toggle_value(input_value)
    begin
      input_value.to_s.to_bool
    rescue => e
      Rails.logger.error "Error converting toggle value: #{e.message}"
      false
    end
  end

  def load_editable_contact_fields
    @editable_contact_field_names = is_assumed_user? ? Account.current.contact_form.contact_fields.pluck(:name) : current_user.editable_contact_fields.pluck(:name)
  end

  def validate_location_id
    location_id = params.dig(:user, :location_id)
    return if location_id.blank? || Account.current.cmdb_locations.exists?(id: location_id)
    @user.errors.add(:location_id, message: :location, location: location_id)
    api_responder(false, @user)
  end
end
