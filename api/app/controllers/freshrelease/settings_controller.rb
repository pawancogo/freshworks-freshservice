class Freshrelease::SettingsController < ApiApplicationController
  skip_before_action :before_load_object, :load_object, :after_load_object
  before_action :load_app, except: [:signup_account, :link_account, :slack_status, :slack_channels, :rts]
  before_action :set_domain, except: [:signup_account, :slack_status, :slack_channels, :rts]
  before_action :set_payload
  before_action :validate_create_or_link_projects_or_tasks, only: [:create_fr_project, :link_fr_project, :unlink_fr_project, :create_issue, :unlink_issue]
  before_action :update_agent_data, only: [:process_models], if: :add_agent_api?
  before_action :set_activity_data, only: [:create_issue, :create_fr_project, :link_fr_project, :unlink_issue, :unlink_fr_project]
  before_action :validate_permission, only: [:fetch_linked_fr_projects, :linked_issues]
  skip_before_action :check_privilege, only: [:notifications, :slack_status, :rts]
  # after_action :process_response, only: []
  # after_action :build_response

  include FreshreleaseConfig
  include Itil::PermissibleMethods
  include Freshrelease::SlackHelper

  ERROR = {"422" => "Params incorrect"}
  SUCCESS_CODES = (200...300).to_a
  NOTIFICATIONS = %w(plan_change account_cancelled project_changed issue_changed domain_changed)
  AFTER_FILTERS = { signup_account: :install_freshrelease, link_account: :install_freshrelease, unlink_account: :uninstall_freshrelease,
      create_issue: :add_fr_resource, link_fr_project: :add_fr_project, create_fr_project: :add_fr_project,
      unlink_issue: :remove_fr_resource, unlink_fr_project: :remove_fr_project }
  ACTIONS_NOTIFICATION = {project_deleted: "project_deleted", project_key_changed: "project_key_changed", issue_deleted: "issue_deleted", plan_downgraded: "plan_downgraded", domain_changed: "domain_changed"}
  USER_SCOPE_BLACKLIST = %w(linked_issues fetch_linked_fr_projects)
  NEW_OR_LINK_ACCOUNT_ACTIONS = %w(link_account signup_account)

  REMOTE_RESOURCE_TYPES = TicketConstants::ESM_TICKET_TYPES_BY_NAME.map do |name, _id|
    { name => { name: 'incidents', fs_privileges: :edit_ticket_properties } }
  end.inject(:merge).merge!({
    'Change' => { name: 'changes', fs_privileges: :edit_changes },
    'Problem' => { name: 'problems', fs_privileges: :edit_problems },
    'Asset' => { name: 'assets', fs_privileges: :manage_ci },
    'Helpdesk::Ticket' => { name: 'incidents', fs_privileges: :edit_ticket_properties }
  }).freeze

  FreshreleaseConfig::FRESHRELEASE_REST_API.keys.each do |action_name|
    define_method action_name do
      @payload ||= {}

      @response_data = make_api(action_name, @domain, params,  @payload)
      execute_custom_after_actions action_name, @response_data, params
      render "/response", status: @response_data[:status]
    end
  end

  FreshreleaseConfig::FRESHRELEASE_APIS.each do |action_name|
    define_method action_name do
      @response_data = Integrations::Freshrelease::Client.new.send(action_name, params)
      render "/response"
    end
  end

  def validate_permission
    resource_id = params.dig(:placeholder, :resourceId)
    resource_type = params.dig(:placeholder, :resourceType)

    if resource_type.blank?
      Rails.logger.warn("Resource type is blank. Skipping permission validation.")
      render_request_error(:access_denied, 403) && return
    end

    resource_module = INTEGRATED_RESOURCE_TYPES[resource_type.to_sym]
    if resource_module.nil?
      Rails.logger.error("Invalid resource type: #{resource_type}")
      render_request_error(:access_denied, 403) && return
    end

    result = current_account.send(resource_module).permissible(current_user).where(display_id: resource_id)
    return if result.present?

    Rails.logger.warn("Permission validation failed for resource_type: #{resource_type}, resource_id: #{resource_id}")
    render_request_error(:access_denied, 403) && return
  end

  # Common method for all action modals like add or remove agents, add or remove projects, etc.
  def process_models
    # moving sync of agents to the start since placing the sync logic in the last will update db values regardless of api results,
    # also to maintain the compatability of the process_models method with both agents and projects.

    model = params[:model]
    action = params[:operation].to_sym
    model_obj = @installed_app.configs[:inputs][model.to_sym]

    if model == "agents" && (action == :add || action == :remove)
      api_response = sync_users_to_fr(params)
      unless SUCCESS_CODES.include?(api_response[:status])
        @response_data = api_response
        render '/response', status: @response_data[:status]
        return
      end
    end

    case action
    when :add
      param_data = params[:data]
      param_data.each do |data|
        model_obj.push(data)
      end
      @installed_app.save!
      @response_data = {body: "#{model} added", status: 200}
    when :remove
      model_obj.delete_if { |i| i[params[:key]] == params[:query] }
      @installed_app.save!
      @response_data = {body: "#{model} removed", status: 200}
    else
      model_obj
      @response_data = @installed_app.configs[:inputs][model.to_sym]
    end
    render '/response'
  end

  def notifications
    begin
      if NOTIFICATIONS.include?(params["event"])
        safe_send("#{params["event"]}")
      else
        @response_data = {status: 400}
      end
      render "/response"
    rescue => e
      NewRelic::Agent.notice_error(e)
      @response_data = {status: 500, body: "Something went wrong"}
      render "/response"
    end
  end

  def slack_status
    @response_data = { installed: !!current_account.installed_app_data(:service_bot_slack) }
    render "/response", status: :ok
  end

  def slack_channels
    init_slack_channel_list
    @response_data = { collab_enabled: @is_collaboration_enabled, slack_channels: @channels_data }
    render '/response', status: :ok
  end

  def rts
    if current_account.chatbot_setting.blank?
      @response_data = {status: 404, body: 'RTS is not installed'}
      render "/response", status: :not_found and return
    end
    @response_data = {rts_account_id: current_account.chatbot_setting.rts_account_id , rts_secret_key: encrypt_rts_key}
    render "/response", status: :ok
  end

  private

  def validate_create_or_link_projects_or_tasks
    return render_request_error(:invalid_param_error, :bad_request) unless mandatory_params_present?
    return if  validate_create_project_params || (remote_id_present_project_tasks_params? || remote_resource_type_present_project_tasks_params?)
    validate_associations
  end

  def validate_create_project_params
    params[:placeholder].blank? && (params[:remote_resource_id].blank? || project_params(:remote_resource_type).blank?)
  end

  def remote_id_present_project_tasks_params?
    return false if params[:placeholder].blank?
    project_tasks_params(:resourceId).blank?
  end

  def remote_resource_type_present_project_tasks_params?
    return false if params[:placeholder].blank?
    project_tasks_params(:resourceType).blank?
  end

  def validate_associations
    resource_type = project_params(:remote_resource_type) || project_tasks_params(:resourceType)
    return render_request_error(:invalid_param_error, 400) unless valid_fs_resource_type?(resource_type)
    return if fr_privileges? && fs_privileges?(resource_type) && load_fs_entity(REMOTE_RESOURCE_TYPES[resource_type][:name]).present?
    render_request_error(:access_denied, 403)
  end

  def mandatory_params_present?
    # project linking and creating
    # project id will be present in case of unlinking the association
    return true if params[:project_id].present? || params[:project].present?
    # issue is present in param check
    params[:issue].present? || params[:issue_id].present?
  end

  def project_params(project_param)
    params[project_param]
  end

  def project_tasks_params(project_task_param)
    params[:placeholder][project_task_param]
  end

  def permissible_assets
    Account.current.config_items.permissible(User.current).active
  end

  def valid_fs_resource_type?(fs_resource_type)
    REMOTE_RESOURCE_TYPES.key?(fs_resource_type)
  end

  def load_fs_entity(resource_type)
    # fetching the remote resource type id (fs entity id) from project and project tasks params
    # Possible values of Resource type - Tickets, Problems, Changes, Assets
    resource_id = project_params(:remote_resource_id) || (project_tasks_params(:remote_resource_id) || project_tasks_params(:resourceId))
    @fs_entity ||= send("permissible_#{resource_type}").find_by(display_id: resource_id)
  end

  def fr_privileges?
    fr_native_pm_enabled? || current_user.can_work_or_manage_projects?
  end

  # Freshrelease two product integration
  def fr_native_pm_enabled?
    Account.current.fr_app.present? && !Account.current.features_included?(:fr_project)
  end

  def fs_privileges?(resource_type)
    current_user.privilege?(REMOTE_RESOURCE_TYPES[resource_type][:fs_privileges])
  end

  def load_app
    @installed_app = current_account.installed_app_data("freshrelease")
    return if @installed_app.present?
    @response_data = {status: 404, body: "Freshrelease not installed"}
    render "/response"
  end

  def set_payload
    @payload = {}
    @payload[:user_email] = @current_user.email if (current_account.fr_pm_enabled? || current_account.features_included?(:freshrelease)) && USER_SCOPE_BLACKLIST.exclude?(action_name)
    return unless NEW_OR_LINK_ACCOUNT_ACTIONS.include?(action_name)
    @payload[:product_api_key] = @current_user.single_access_token
    @payload[:api_key] = params[:api_key] if params[:api_key]
    params["setting"][:pod_info] = fetch_shard.region
  end

  def set_domain
    @domain = params[:subdomain] || @installed_app.configs[:inputs][:domain]
  end

  def add_agent_api?
    params[:data].present? && params[:operation] == 'add'.freeze && params[:model] == 'agents'.freeze
  end

  # To-do: Need to think about usage of user_id's
  def update_agent_data
    agent_ids = params_hash(params[:data]).each_with_object([]) { |data, res| res << data[:id] }
    agent_list = current_account.agents.includes(:user).where(id: agent_ids) || []
    params[:data] = agent_list.map { |agent| { id: agent.id, email: agent.email, name: agent.name } }
  end

  def sync_users_to_fr(params)
    # emails = JSON.parse(params[:data])
    emails = params_hash(params[:data])
    user_emails = emails.map { |x| x["email"] }
    projects = @installed_app.configs[:inputs][:projects]
    data = users_api_params(params[:operation].to_s, projects, user_emails)
    make_api("#{params[:operation]}_#{params[:model]}".to_sym, @domain, data, {})
  end

  def users_api_params(operation, projects, user_emails)
    data = {}
    case operation
    when 'add'
      data["setting"] = { users: user_emails.map { |email| {"email":email} } }
    when 'remove'
      data["setting"] = { users: {emails: user_emails} }
    end
    data
  end

  def execute_custom_after_actions(action_name, response_data, request_data)
    return if AFTER_FILTERS[action_name].nil? || response_data[:error]
    safe_send(AFTER_FILTERS[action_name].to_s, response_data[:body], request_data)
  end

  def uninstall_freshrelease(response_data = nil, request_data = nil)
    @installed_app.destroy
  end

  # a wrapper function to use the existing add_fr_resource method for projects
  def add_fr_project(response_data, request_data)
    return if request_data["no_association"].present?
    add_fr_resource response_data, request_data, "project"
  end

  # a wrapper function to use the existing remove_fr_resource method for projects
  def remove_fr_project(response_data, request_data)
    remove_fr_resource response_data, request_data, "project_key"
  end

  def remove_fr_resource(response_data, request_data, remote_id_field = "issue_id")
    integratable_type_for_asset = 'Asset'
    remote_integratable_id = request_data[remote_id_field].to_s
    case remote_id_field
    when "issue_id"
      local_integratable_id = request_data["placeholder"]["resourceId"]
      local_integratable_type = INTEGRATABLE_TYPE_MAP[request_data["placeholder"]["resourceType"]]
    when "project_key"
      local_integratable_id = request_data["remote_resource_id"]
      local_integratable_type = INTEGRATABLE_TYPE_MAP[request_data["remote_resource_type"]]
    end

    if INTEGRATABLE_TYPE_MAP[integratable_type_for_asset].eql?(local_integratable_type)
      @installed_app.integrated_resources.find_by(local_integratable_id: local_integratable_id, local_integratable_type: integratable_type_for_asset, remote_integratable_id: remote_integratable_id)&.destroy
    else
      @installed_app.integrated_resources.find_by(local_integratable_id: local_integratable_id, local_integratable_type: local_integratable_type, remote_integratable_id: remote_integratable_id)&.destroy
    end

    # Push the dissociation activity to central
    fr_item_type = (remote_id_field == "issue_id") ? "issue" : "project"
    log_activity(local_integratable_type, local_integratable_id, fr_item_type, "detached")
  end

  def project_changed
    project_key = params.dig("details", "project_key")
    case params.dig("details", "action")
    when ACTIONS_NOTIFICATION[:project_key_changed]
      old_project_key = params.dig("details", "old_project_key")
      modified_projects = @installed_app.integrated_resources.where(remote_integratable_id: old_project_key)
      @response_data = {status: modified_projects.update_all(remote_integratable_id: project_key) ? 200 : 400}
    when ACTIONS_NOTIFICATION[:project_deleted]
      deleted_projects = @installed_app.integrated_resources.where(remote_integratable_id: project_key)
      deleted_projects.each { |integrated_resource| Rails.logger.info "Destroying Integrated Resource object #{integrated_resource.attributes.slice('remote_integratable_id', 'local_integratable_id', 'local_integratable_type', 'config_data')}" }
      @response_data = {status: deleted_projects.destroy_all ? 200 : 400}
    else
      @response_data = {status: 400}
    end
  end

  def issue_changed
    if params.dig("details", "action") == ACTIONS_NOTIFICATION[:issue_deleted]
      issue_id = params.dig("details", "issue_id")
      deleted_issues = @installed_app.integrated_resources.where(remote_integratable_id: issue_id)
      @response_data = {status: deleted_issues.destroy_all ? 200 : 400}
    else
      @response_data = {status: 400}
    end
  end

  def plan_change
    if params.dig("details", "action") == ACTIONS_NOTIFICATION[:plan_downgraded]
      uninstall_freshrelease
      @response_data = {status: 200}
    else
      @response_data = {status: 400}
    end
  end

  def account_cancelled
    uninstall_freshrelease
    @response_data = {status: 200}
  end

  def domain_changed
    new_domain = params.dig("details", "new_domain")
    valid_request = params.dig("details", "action") == ACTIONS_NOTIFICATION[:domain_changed] && new_domain.present?
    return ( @response_data = {status: 400} ) unless valid_request
    @installed_app.configs[:inputs][:domain] = new_domain
    @response_data = { status: @installed_app.save ? 200 : 500 }
  end

  def set_activity_data
    @activity_data = params.delete(:activity_data)
  end

  def encrypt_rts_key
    JWE.encrypt(current_account.chatbot_setting.rts_key, API_SECRET, alg: 'dir')
  end
end
