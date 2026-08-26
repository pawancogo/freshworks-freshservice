# frozen_string_literal: true

class Export::Agent < Export::UserExportBase

  def initialize(csv_hash, portal_url)
    @csv_hash = csv_hash
    @portal_url = portal_url
  end

  def export_data(all_agents, client_ip)
    @all_agents = all_agents
    csv_string = build_csv_string
    check_and_create_export(:agent, get_options(client_ip))
    build_file(csv_string, 'agent'.freeze)
    mail_to_user
  end

  def get_options(client_ip)
    Export::Options::Agent::Service.build_options({
      exported_fields: @csv_hash,
      all_agents: @all_agents,
      client_ip: client_ip
    })
  end

  def export_contact_details(user_ids)
    @export_contact_details = true
    @user_ids = user_ids
    build_csv_string
  end

  private

  def preload_associations
    associations = [{user: []}]
    @csv_hash.each do |_, value|
      case value
        when 'location_name'.freeze
          associations.first[:user].push(:location)
        when 'reporting_manager'.freeze
          associations.first[:user].push(:flexifield)
        when 'member_of'.freeze, 'observer_of'.freeze
          associations.push(:agent_groups)
          load_group_hash
        when 'agent_level'.freeze
          @scoreboard_level = Hash[Account.current.scoreboard_levels.map { |level| [level.id, level.name] }]
        when *Agent::EXPORT_APPROVAL_KEYS
          load_group_hash
          @all_pending_approvals = Account.current.approval_module_mappings.agent_actions.requested.group_by(&:actionable_data)
      end
    end
    associations
  end

  def map_csv(csv)
    @user_custom_fields = User.current.custom_field_aliases.map(&:to_sym)
    @workspace_mapping = Hash[Account.current.workspaces.pluck(:display_id, :name)].transform_values! { |workspace_name| workspace_name.strip.downcase }
    fetch_agents_excluding_fw_support.find_each do |agent|
      csv_data = []
      @csv_hash.each do |_, val|
        data = strip_formula_injection(get_field_value(val.to_sym, agent))
        csv_data << escape_html(data)
      end
      csv << csv_data if csv_data.any?
    end
  end

  def build_csv_string
    CSVBridge.generate do |csv|
      csv << @csv_hash.keys
      map_csv(csv)
    end
  end

  def fetch_agents
    if @export_contact_details
      Account.current.all_agents.where(user_id: @user_ids)
    else
      (@all_agents ? Account.current.all_agents.includes(preload_associations) : Account.current.agents.includes(preload_associations))
    end
  end

  def fetch_agents_excluding_fw_support
    if @export_contact_details
      Account.current.all_agents_excluding_fw_support.where(user_id: @user_ids)
    else
      (@all_agents ? Account.current.all_agents_excluding_fw_support.includes(preload_associations) : Account.current.agents_excluding_fw_support.includes(preload_associations))
    end
  end

  def get_field_value(field, agent)
    case field
      when :roles_scope, :agent_level, :member_of, :observer_of, :last_active_on, :reporting_manager, :deleted, :member_of_pending_approval, :observer_of_pending_approval, :license_type, :workspaces, :freddy_copilot_license, :belongs_to_client, :ticket_workspace_head
        safe_send(field, agent)
      else
        if user_fields.include?(field)
          formatted_value(field, agent.user)
        else
          agent.public_send(field)
        end
    end
  end

  def user_fields
    @user_fields ||= [:department_names_csv, :description, :address] + @user_custom_fields
  end

  def roles_scope(agent)
    agent_roles = agent.user.user_roles_with_scope
    return nil if agent_roles.blank?
    user_roles = {}
    User::SCOPE_MAPPING_BY_TOKEN.each { |_str, key| user_roles[key] = [] }
    agent_roles.each do |roles|
      scope = {role_name: roles[:role_name], assignment_scope: User::TOKEN_MAPPING_BY_SCOPE[roles[:scope]] }
      scope[:groups] = agent.groups.where(id: roles[:group_id]).map(&:name).join(',') if roles[:scope] == User::SCOPE_MAPPING_BY_TOKEN['specified_groups']
      scope.merge!(workspace_name: @workspace_mapping[roles[:workspace_id]]) if Account.current.more_than_one_workspace?
      user_roles[roles[:scope]] << scope
    end
    user_roles.values.flatten.to_json
  end

  def agent_level(agent)
    return unless @scoreboard_level
    res_level_id = agent.scoreboard_level_id || @scoreboard_level.key(ScoreboardLevel::LEVELS_HASH[:beginner])
    @scoreboard_level[res_level_id]
  end

  def workspaces(agent)
    agent.workspaces.visible.map(&:name).compact.join(',')
  end

  # @account_group_hash loads only groups but agent.agent_groups loads Itil:Cabs as well, hence there is a possibility of empty values. So compact is used.
  def member_of(agent)
    @account_group_hash.values_at(*agent.agent_groups.where(observer: false).map(&:group_id)).compact.join(',')
  end

  # @account_group_hash loads only groups but agent.agent_groups loads Itil:Cabs as well, hence there is a possibility of empty values. So compact is used.
  def observer_of(agent)
    @account_group_hash.values_at(*agent.agent_groups.where(observer: true).map(&:group_id)).compact.join(',')
  end

  def last_active_on(agent)
    date_in_account_format(agent.last_active, :short_account_date) if agent.user&.last_active
  end

  def reporting_manager(agent)
    get_manager_email(:reporting_manager, agent)
  end

  def deleted(agent)
    !agent.user.deleted
  end

  def member_of_pending_approval(agent)
    group_names(@all_pending_approvals[agent.user_id]&.select(&:member_added?)&.map(&:actionable_id))
  end

  def observer_of_pending_approval(agent)
    group_names(@all_pending_approvals[agent.user_id]&.select(&:observer_added?)&.map(&:actionable_id))
  end

  def license_type(agent)
    Agent::LICENSE_TYPE_MAPPING[agent.license_type.to_sym]
  end

  def group_names(group_ids)
    @account_group_hash.values_at(*group_ids).compact.join(',') || ''
  end

  def freddy_copilot_license(agent)
    !agent.user.deactivated_agent? && agent.user.co_pilot_user?
  end

  def belongs_to_client(agent)
    agent.user.client&.name
  end

  def ticket_workspace_head(agent)
    nil
  end

  def load_group_hash
    @account_group_hash ||= Hash[Account.current.groups_from_cache.map { |group| [group.id, group.name] }]
  end

  def mail_to_user
    export_params = {
      user: User.current,
      domain: @portal_url,
      url: hash_url(@portal_url)
    }
    export_params.merge!(WorkspaceStrategies::Helpers::Agent.fetch('export_agents_additional_params', User.current))
    DataExportMailer.agent_export(export_params).deliver_custom
  end
end
