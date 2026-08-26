module AgentsHelper
  include Cmdb::LocationsHelper
  include RolesHelper
  include UsersProfileHelper

  TOOLBAR_LINK_OPTIONS = {  remote: true,
                            :"data-method" => 'get',
                            :"data-type" => 'script',
                            :"data-hide-before" => '.list-page-body',
                            :"data-loading" => 'agents-list',
                            :"data-loading-classes" => 'sloading loading-small'
                          }

  AGENT_SORT_ORDER_COLUMN = [:name, :last_request_at, :created_at, :email]
  AGENT_SORT_ORDER_TYPE = [:ASC, :DESC]
  AGENT_TABS_LIST = [:active, :occasional, :deactivated]
  AGENT_TYPE_TAB_LIST = [:it_agent, :business_agent].freeze

  BUSINESS_AGENT_INACCESSIBLE_MODULE_PRIVILEGES = {
    view_problems: :problems,
    view_changes: :changes,
    view_releases: :releases,
    view_alerts: :alerts,
    view_schedules: :oncall,
    view_ci: :cmdb,
    view_contracts: :contracts,
    view_purchase_orders: :orders,
    view_projects: :software_project
  }.deep_freeze

  IT_AGENT_STATES = [
    ['agent.full_time_agent', 'active'],
    ['agent.occasional_agent', 'occasional'],
    ['agent.deactivate_agent', 'deactivated']
  ].freeze

  BUSINESS_AGENT_STATES = [
    ['agent.full_time_agent', 'active'],
    ['agent.deactivate_agent', 'deactivated']
  ].freeze

  SCOPE_TEXT_MAPPING = [
    [:all, :gl, 'agent.global'],
    [:group, :all_g, 'agent.group'],
    [:spec_group, :spec_g, 'agent.spec_group'],
    [:assigned, :res, 'agent.individual']
  ]

  WORKSPACE_MANAGER_DEFAULT_ROLES = Workspaces::Managers::RolesHandler.build_default_manager_roles
  SCOPE_TEXT = Hash[SCOPE_TEXT_MAPPING.map { |i| [i[0], i[2]] }]
  SCOPE_VAL_MAP = Hash[SCOPE_TEXT_MAPPING.map { |i| [i[1], i[0]] }]

  TOGGLE_MAPPING = [
    [:toggle_shortcuts,         :shortcuts_enabled],
    [:toggle_accessibility,     :accessibility_enabled],
    [:toggle_work_schedule_banner, :work_schedule_banner_disabled],
    [:toggle_dew_migration_banner, :dew_migration_banner_dismissed]
  ]

  TOGGLE_ACTION_VS_PREFERENCE = Hash[TOGGLE_MAPPING.map { |t| [t[0], t[1]] }]

  def check_agents_limit
    content_tag(:div, fetch_upgrade_error_msg, {class: "errorExplanation"}, false) if current_account.reached_agent_limit?
  end

  def custom_fields
    is_assumed_user? ? Account.current.contact_form.contact_fields.select { |cf| cf.custom_field? } : current_user.viewable_custom_contact_fields
  end

  def email_alias_already_taken(eml)
    v2_user = Freshid::V2::Models::User.find_by_alias(eml)
    v2_user && v2_user.email != eml
  end

  def get_user_departments(departments)
    dep = []
    departments.each do |d|
       dep << ["{id:#{d.id}, name:'#{escape_javascript(d.name)}'}"]
    end
    dep.join(',')
  end

  # 1. To edit and agent with manage_account, the current_user must also have manage_account
  def can_edit?(agent, options = {})
    !(agent.user.privilege?(:manage_account, nil, options: options) && !current_user.privilege?(:manage_account, nil, options: options))
  end

  def restricted_workspaces_hash(agent, rw_hsh = {}, filters: {})
    filtered_gatekeeper_workspaces(agent, filters).each { |ws| rw_hsh[ws.display_id] = ws.name }
    rw_hsh
  end

  def filtered_gatekeeper_workspaces(agent, filters)
    workspaces = filters[:role_id].present? ? agent.gatekeeper_workspaces_with_role(role_id) : agent.gatekeeper_workspaces
    gatekeeper_workspaces = agent.filter_sole_manager_workspaces(workspaces)
    filter_workspaces_by_template_type(gatekeeper_workspaces, filters[:template_type_like])
  end

  def filter_workspaces_by_template_type(workspaces, template_type_like)
    return workspaces if template_type_like.blank?

    case template_type_like
    when :it
      workspaces.select(&:it_like_template?)
    when :business
      workspaces.reject(&:it_like_template?)
    else
      raise(StandardError, "Invalid template type: #{template_type_like}")
    end
  end

  def only_leader_groups_across_workspaces(agent)
    workspace_ids = nil
    if Account.current.restricted_groups_in_secondary_workspaces?
      workspace_ids = agent.workspaces.map(&:display_id)
      workspace_ids.delete(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    end
    workspace_ids = WorkspaceStrategies::Helpers::Agent.fetch('sole_group_leader_workspace_ids', workspace_ids)
    agent.only_leader_groups(workspace_ids)
  end

  def agent_type_label_and_text(agent)
    agent_type = agent.occasional ? t('agent.occasional') : t('agent.full_time')
    if Account.current.business_agent_type_addon?
      license_type = I18n.t("export_data.agents.fields.#{agent.license_type}")
      [t('export_data.agents.fields.license_type'), h("#{license_type} (#{agent_type})")]
    else
      [t('export_data.agents.fields.agent_type'), h(agent_type)]
    end
  end

  def can_manage_group?(agent, workspace_id = nil)
    return true if current_user.privilege?(:manage_agents, nil, options: { workspace_id: workspace_id }) &&
                    can_edit?(agent, options: { workspace_id: workspace_id })

    (current_user.privilege?(:manage_agents, nil, options: { workspace_id: workspace_id }) && agent.user != current_user)
  end

  # Should be used only if NOT trial account
  # Move these methods to account.rb and invoke here
  # cleanup trial check after ubx migration
  def available_agents
    return 0 if current_account.subscription_from_cache.trial?
    current_account.subscription.agent_limit - current_account.full_time_agents.size
  end

  def available_business_agent_licenses
    return 0 unless Account.current.business_agent_type_addon?
    current_account.subscribed_business_agent_licenses - current_account.business_agent_count
  end

  def available_passes
    current_account.day_pass_config.available_passes
  end

  def agents_available?
    current_account.subscription_from_cache.trial? || available_agents > 0
  end

  def business_agent_licenses?
    available_business_agent_licenses > 0
  end

  def fetch_available_licenses
    license_type = params.fetch(:license_type, 'it_agent')
    if(license_type == 'it_agent')
      [agents_available?, available_agents]
    else
      business_licenses = available_business_agent_licenses
      [business_licenses > 0, business_licenses]
    end
  end

  def business_agent_unaccessible_modules(user)
    current_abilities = user.abilities
    removing_modules = []
    BUSINESS_AGENT_INACCESSIBLE_MODULE_PRIVILEGES.each do |privilege, module_name|
      removing_modules << module_name if current_abilities.include?(privilege)
    end
    removing_modules
  end

  def passes_available?
    available_passes > 0
  end

  def fetch_upgrade_error_msg
    if privilege?(:manage_account)
      t('maximum_agents_admin_msg', subscription_url: current_account.subscription_url)
    else
      t('maximum_agents_msg').html_safe
     end
  end

  def agents_exceeded?(agent, is_cloned)
   if agent.new_record? || (is_cloned && !agent.occasional?)
     current_account.reached_agent_limit?
   else
     agent.occasional?
   end
 end

  def full_time_disabled?(agent, is_cloned)
   if agent.new_record? || is_cloned
     current_account.reached_agent_limit?
   elsif agent.occasional?
     current_account.reached_agent_limit?
   else
     false
   end
 end

 def agent_list_tabs
  return esm_addon_list_tabs if Account.current.business_agent_type_addon? || ws_creation_for_pro_enterprise?
  return if ws_creation_for_non_msp?
  state = params.fetch(:state, "active")
  agents_count = Agent.get_agents_count_by_tab
  AGENT_TABS_LIST.each_with_index.map do |tab, _index|
    content_tag(:li, class: "#{(state == tab.to_s) ? 'active' : '' } without-count") do
      link_to((t("agent_list.tab.#{tab}") + agent_count_dom(agents_count["#{tab}_count"])).html_safe,
              "/agents/filter/#{tab}") +
      content_tag(:div, '', class: "active-indicator")
    end.to_s.html_safe
  end.join.html_safe
 end

  # rubocop:disable Cop/CopDisableFinder, Rails/OutputSafety
  def esm_addon_list_tabs
    license_type = params.fetch(:license_type, 'it_agent')
    selected_state = params.fetch(:state, "active")
    AGENT_TYPE_TAB_LIST.map do |agent_type|
      selected = (license_type == agent_type.to_s)
      current_state = selected ? selected_state : 'active'
      current_count = Agent.filter_condition(current_state, nil, agent_type).includes(:user).count unless ws_creation_for_non_msp?

      content_tag(:li, class: "#{anchor_class_name(selected)}") do
        agent_count_dom = agent_count_dom(current_count, selected) unless ws_creation_for_non_msp?
        link_to((t("agent_list.tab.#{agent_type}") + agent_count_dom.to_s).html_safe,
                "/agents/filter/active?license_type=#{agent_type}") +
        content_tag(:div, '', class: "active-indicator")
      end.to_s.html_safe
    end.join.html_safe
  end
  # rubocop:enable Cop/CopDisableFinder, Rails/OutputSafety

  def agent_states(license_type)
    license_type = license_type || 'it_agent'
    states = (license_type == 'it_agent') ? IT_AGENT_STATES : BUSINESS_AGENT_STATES
    transformed_state = []
    states.each do |agent_state|
      transformed_state << [I18n.t(agent_state[0]), "/agents/filter/#{agent_state[1]}?license_type=#{license_type}"]
    end
    transformed_state
  end

  def selected_agent_type
    license_type = params.fetch(:license_type, 'it_agent')
    "/agents/filter/#{params[:state]}?license_type=#{license_type}"
  end

  def letter_filter_link_params(letter, state, license_type)
    link_params = { letter: letter, state: state || 'active' }
    link_params.merge!({ license_type: license_type || 'it_agent' }) if Account.current.business_agent_type_addon? || ws_creation_for_pro_enterprise?
    link_params
  end

  def it_agent_available_text
    # Also calculated for trial ubx accounts, to be removed and use available_agents
    available_count = current_account.subscription.agent_limit.to_i - current_account.full_time_agents.size
    available_text = (available_count > 0) ? t('agent.available_seats', count: available_count) : t('agent.no_seats')
    "(#{available_text})"
  end

  def business_available_text
    available_licenses = available_business_agent_licenses
    if available_licenses > 0
      "(#{t('agent.available_seats', count: available_licenses)})"
    else
      t('agent.no_seats')
    end
  end

  def full_time_text(is_edit_page, agent)
    show_count_text = !Account.current.subscription.trial? && (agent.new_record? || agent.occasional?)
    count_text = show_count_text ? (agents_available? ? t('agent.available_seats', count: available_agents ) : t('agent.no_seats')) : ''
    content_tag(:div, class: 'agent-type agent-type-same-line') do
      concat(content_tag(:span, t('agent.full_time'), class: 'type'))
      concat(content_tag(:small, count_text, class: 'day-pass-availability')) if !is_edit_page && count_text.present?
      concat(content_tag(:p, CustomTranslate.by_cloud_strategy('agent.it_agent_type_description'), class: 'agent-type-license-limit desc')) if !is_edit_page
    end
  end

  def occasional_text(is_edit_page)
    count_text = I18n.t('agent.day_passes_available', count: available_passes)
    content_tag(:div, class: 'agent-type agent-type-same-line') do
      concat(content_tag(:span, t('agent.occasional'), class: 'type'))
      concat(content_tag(:small, count_text, class: 'day-pass-availability')) if !is_edit_page && count_text.present?
      concat(content_tag(:p, t('agent.occasional_type_description'), class: 'agent-type-license-limit desc')) if !is_edit_page
    end
  end

  def license_type_agent_type(agent)
    if agent.new_record?
      has_license = agents_available? ? true : false
      [true, has_license]
    else
      [agent.it_agent?, !agent.occasional?]
    end
  end

  def agent_count_dom(count, selected = false)
    highlight_class = selected ? 'agent-list-count-highlight' : ''
    content_tag(:span, count, class: "agent-list-count #{highlight_class} no-shadow", data: { agent_count: count })
  end

  def agent_list_sort
    sort_list = AGENT_SORT_ORDER_COLUMN.map do |sort|
      [t("agent_list.sort.#{sort}"), "?order=#{sort}", (@current_agent_order == sort)]
    end
    order_list = AGENT_SORT_ORDER_TYPE.map do |o_type|
      [t("agent_list.sort.#{o_type.to_s.downcase}"), "?order_type=#{o_type}", (@current_agent_order_type == o_type)]
    end

    dropdown_menu sort_list.concat([[:divider]]).concat(order_list), TOOLBAR_LINK_OPTIONS
  end

  def current_agent_order
    @current_agent_order ||= set_cookie :order, "name"
  end

  def current_agent_order_type
    @current_agent_order_type ||= set_cookie :order_type, "ASC"
  end

  def group_names
    @agent.groups.pluck(:name).join(', ')
  end

  # Will set a cookie until the browser cache is cleared
  def set_cookie type, default_value
    cookies[type] = (params[type] ? params[type] : ( (!cookies[type].blank?) ? cookies[type] : default_value )).to_sym
  end

  def last_active_on_tooltip(agent)
    return "class='faded'" if agent.last_active.blank?
    return "class ='tooltip' title='#{t('active_now')}'" if current_user.id == agent.user.id
    "class='tooltip' title='#{t('agent_list.sort.last_request_at')} #{formated_date(agent.last_active, format: :short_day_with_week)}'"
  end

  def last_active_on_words(agent)
    last_active = agent.last_active
    return t('agent.no_activity') if last_active.blank?
    if current_user.id == agent.user.id
      t('now')
    elsif last_active.today?
      t('today')
    elsif last_active.to_date == Date.yesterday
      t('yesterday')
    else
      t('agent.days_ago', :days => distance_of_time_in_words_to_now(last_active))
    end
  end

  def get_scope_text(scope)
    SCOPE_TEXT[scope]
  end

  def acc_matching_scopes(account, merged_scopes)
    user_scopes = get_matching_scope(merged_scopes)
    user_scopes = user_scopes.except(:asset) unless account.ham_enabled?
    user_scopes = user_scopes.except(:contract) unless account.features_included?(:contract)
    user_scopes = user_scopes.except(:problem, :change, :release) unless account.features_included?(:itil_modules)
    user_scopes
  end

  def sidebar_content
    content_for :sidebar do
      content_tag(:div, class: 'sidepanel helpcard') do
        concat(content_tag(:h3, t('itil.agent.title'), class: 'title'))
        if Account.current.account_additional_settings_from_cache.flags["er_report_manage_access"]
          concat(content_tag(:p, t("itil.agent.helptext_new").html_safe))
          concat(
            content_tag(:p) do
              link_to(t("itil.agent.helptext_url1"), "https://support.freshservice.com/support/solutions/articles/154760-setting-agent-roles-and-permissions", target: "_blank", rel: "noopener noreferrer", class: "helptext-url")
            end
          )
        else
          concat(content_tag(:p, t("itil.agent.helptext").html_safe))
        end
        if Account.current.business_agent_type_addon?
          plan_name = current_account.subscription_from_cache.subscription_plan.display_name
          concat(content_tag(:h3, t('itil.agent.license_types'), class: 'title'))
          if Account.current.account_additional_settings_from_cache.flags["er_report_manage_access"]
            concat(content_tag(:p, t("itil.agent.helptext_new_para").html_safe))
            concat(content_tag(:p, t("itil.agent.helptext_new_para1").html_safe))
            concat(
              content_tag(:p) do
                link_to(t("itil.agent.helptext_url"), "https://support.freshservice.com/support/solutions/articles/50000005584-agent-and-license-types", target: "_blank", rel: "noopener noreferrer", class: "helptext-url")
              end
            )
          else
            concat(content_tag(:p, t("itil.agent.it_agent_helptext", plan_name: plan_name).html_safe))
            concat(content_tag(:p, t("itil.agent.business_agent_helptext", plan_name: plan_name).html_safe))
          end
        end
        concat(render partial: 'itil/shared/manage_fw_agent_access', locals: {roles:  Account.current.roles_from_cache, workspaces: current_user.user_workspaces(:view_agents), showManageAccess: current_user.privilege?(:manage_agents)}) if WorkspaceStrategies::Helpers::Agent.fetch(:freshworks_support_mode_validation, Account.current)
      end
    end
  end

  def render_agent_tickets
    users_active_cis = @agent.user.config_items.active.includes([:ci_type, :agent, :user])
    output = %(
      <div id="change_tabs" class="cmdb_tabs">
      <ul class="tabs" data-tabs="tabs"><li>
      <a href="#user_tickets" id="user_ticketsTab" class="icon-ticket tooltip" title="#{t('user.assigned_tickets')}">
      #{t('user.tickets')}
    )
    output << %(<span id ="ticketsCount">(#{@recent_unresolved_tickets.size})</span>) unless @recent_unresolved_tickets.blank?
    output << %(</a></li><li><a href="#user_cis" id="user_cisTab" class="icon-cube tooltip" title="#{t(ci_type_to_asset_type('cmdb.items.list.used_cis'))}">#{t(ci_type_to_asset_type('user.cis'))})
    output << %(<span id ="cisCount">(#{users_active_cis.size})</span>) unless users_active_cis.blank?
    output << %(</a></li></ul>)
    output << %(</div><div class="tab-content cmdb_tabs_content"><div id='user_tickets' class="detailed_view">)
    output << (@recent_unresolved_tickets.empty? ? t('agent_assigned_info') : render(:partial => "tickets", :object => @recent_unresolved_tickets))
    output << %(</div>
      <div id='user_cis' class="detailed_view">
        #{render :partial => "itil/shared/user_cis", :locals => {:user => @user, :item_type => "agent", :users_active_cis => users_active_cis}}
      </div></div>
    )
    output.html_safe
  end

  def agent_export_allowed_fields
    default_fields = (!Account.current.old_sandbox?) ? Agent::DEFAULT_EXPORT_FIELDS_HR_DATA_MGMT : Agent::DEFAULT_EXPORT_FIELDS
    other_default_fields = (!Account.current.old_sandbox?) ? Agent::OTHER_DEFAULT_EXPORT_FIELDS_HR_DATA_MGMT : Agent::OTHER_DEFAULT_EXPORT_FIELDS
    csv_headers = construct_name_mapping(default_fields)
    if !Account.current.old_sandbox?
      fields = Current.original_user ? Account.current.contact_form.contact_fields : current_user.viewable_contact_fields
      csv_headers.concat(fields.map { |cf_fld| { name: cf_fld.name, label: cf_fld.label } })
    end
    csv_headers.reject! { |field| field[:name].eql?('change_department_head') }
    if !Account.current.old_sandbox?
      csv_headers.reject! { |field| field[:name].eql?('department') }
      csv_headers.reject! { |field| field[:name].eql?('location_id') }
    end
    csv_headers.reject! { |field| field[:name].eql?('department_head') }  if Account.current.esm_cloud_type?
    csv_headers.concat(construct_name_mapping(Agent::EXPORT_LICENSE_TYPE)) if Account.current.business_agent_type_addon?
    csv_headers.concat(construct_name_mapping(other_default_fields))
    csv_headers.concat(construct_name_mapping(Agent::EXPORT_MEMBER_OF))
    csv_headers.concat(construct_name_mapping(Agent::EXPORT_OBSERVER_OF)) if current_account.features_included?(:agent_assignability)
    csv_headers.concat(construct_name_mapping(Agent::EXPORT_APPROVAL_KEYS)) if current_account.features_included?(:secret_groups)
    if Account.current.old_sandbox?
      csv_headers.concat(construct_name_mapping(Agent::EXPORT_TIMEZONE)) if current_account.features_included?(:multi_timezone)
      csv_headers.concat(construct_name_mapping(Agent::EXPORT_TIME_FORMAT))
      csv_headers.concat(construct_name_mapping(Agent::EXPORT_LANGUAGE)) if current_account.features_included?(:multi_language)
      csv_headers.concat(current_account.contact_form.custom_contact_fields.map { |cf_fld| { name: cf_fld.name, label: cf_fld.label } })
    end
    csv_headers.concat(construct_name_mapping(Agent::EXPORT_ROLES_AND_SCOPES))
    csv_headers.concat(construct_name_mapping(Agent::GAMIFICATION_EXPORT_FIELDS)) if WorkspaceStrategies::Helpers::Agent.fetch('gamification_feature_validation', current_account)
    if Account.current.old_sandbox?
      csv_headers.concat(construct_name_mapping(Agent::EXPORT_DESCRIPTION))
      csv_headers.concat(construct_name_mapping(Agent::EXPORT_VIP_USER))
    end
    csv_headers.concat(construct_name_mapping(Agent::EXPORT_LAST_ACTIVE))
    csv_headers.concat(construct_name_mapping(Agent::EXPORT_WORKSPACES)) if current_account.workspace_level_permissions?
    csv_headers.concat(construct_name_mapping(Agent::EXPORT_FREDDY_COPILOT_LICENSE)) if WorkspaceStrategies::Helpers::Agent.fetch('freddy_copilot_validation', current_account)
    csv_headers.concat(construct_name_mapping(Agent::EXPORT_API_KEY_ENABLEMENT_STATUS))
    csv_headers.concat(construct_name_mapping(Agent::EXPORT_BELONGS_TO_CLIENT)) if WorkspaceStrategies::Helpers::Agent.fetch('field_validation_for_client_required')
    csv_headers
  end

  def construct_name_mapping(field_names_arr)
    msp_enabled = Account.current.features_included?(:msp_plugin)
    field_names_arr.map do |field_name|
      field_name_msp_check = ( msp_enabled && (field_name.eql?("department_names_csv") || field_name.eql?("department_head"))) ? field_name + "_msp" : field_name
      { name: field_name, label: I18n.t("export_data.agents.fields.#{field_name_msp_check}")}
    end
  end

  def construct_csv_headers_for_audit_log(field_names_arr)
    audit_log_headers = []
    if !Account.current.old_sandbox?
      fields = Current.original_user ? Account.current.contact_form.contact_fields : User.current.viewable_contact_fields
      audit_log_headers.concat(fields.map { |cf_fld| { name: cf_fld.name, label: cf_fld.label } })
      field_names_arr = field_names_arr - fields.pluck(:name)
    end
    audit_log_headers.concat(construct_name_mapping(field_names_arr))
    audit_log_headers
  end

  def matching_scopes
    matching_scope = get_matching_scope(scopes)
    return matching_scope.transform_values { nil }
  end

  def matching_scopes_adv
    # Sending nil for the modules for which the agent doesn't have scope at all
    # ticket: { scope: nil, groups: nil }
    adv_scopes = {}
    CommonConstants::VIEW_PRIVILEGE_MAPPING.each do |scope_module, view_priv|
      scope_val = find_scope(scope_module)
      adv_scopes[scope_module] = { scope: scope_val.present? ? I18n.t(get_scope_text(scope_val), locale: :en) : nil,
                                   groups: (scope_val == :spec_group) ? user.privileged_groups(view_priv) : nil }
    end
    adv_scopes
  end

  def get_awaiting_approval_groups(agent, is_edit_page, controller_endpoint = false, workspace_id = nil)
    member_group, observer_group, pending_leader_groups = [], [], []
    # if worksapce_id is nil we will query as workspace_id is null in db which will give wrong output
    workspace_id = WorkspaceStrategies::Helpers::Agent.fetch(:agent_visible_workspace_ids, agent) if workspace_id.nil?
    return [member_group, observer_group, pending_leader_groups] unless current_account.secret_groups_enabled? && is_edit_page
    pending_approval_mappings = agent.account.approval_module_mappings.requested.where(actionable_data: agent.user_id, actionable_type: 'Group', workspace_id: workspace_id)
    pending_groups = agent.account.groups.where(id: pending_approval_mappings.map(&:actionable_id).uniq).group_by(&:id)
    group_users = agent.agent_groups.index_by(&:group_id).transform_values { |agent_group| agent_group.observer }
    pending_approval_mappings.each do |approval_mapping|
      group = pending_groups[approval_mapping.actionable_id].first
      temp_agent = {
        id: group.id.to_s,
        value: controller_endpoint ? group.name : escape_javascript(group.name),
        text: controller_endpoint ? group.name : escape_javascript(group.name),
        restricted: group.restricted,
        approval_required: group.approval_required,
        awaiting_approval: true,
        is_leader: approval_mapping.leader_added?,
        grant_leader: approval_mapping.grant_leader?,
        approval_mapping_id: approval_mapping.id
      }
      user_array = if approval_mapping.agent_added?
        (approval_mapping.added_agent_type == :member) ? member_group : observer_group
      elsif approval_mapping.grant_leader?
        group_users[group.id] ? observer_group : member_group
      end
      user_array << temp_agent
      pending_leader_groups << group.id if approval_mapping.leader_added?
    end
    [member_group, observer_group, pending_leader_groups]
  end

  # The requester helper will return list of requesters and their license type from UI. requesters will be an array
  # [[req_obj, lic_type], [req_obj, lic_type]] where user[0] will have user object & user[1] will have license type
  def workspace_requester_to_agent(requesters)
    return if requesters.blank?
    requesters.each do |user|
    user_record = user[:requester]
    license_type = user[:user_licenses][:name]
    occasional = (user[:user_licenses][:occasional] == nil) || user[:user_licenses][:occasional]
      begin
        raise 'Deactivated user cannot be mapped to a workspace' if user_record.deleted?
        user_record.make_agent({license_type: license_type, occasional: occasional}) and next if license_type&.eql?(Agent::LICENSE_TYPE_REVERSE_MAPPING['business'].to_s) && business_agent_licenses?
        user_record.make_agent({license_type: license_type, occasional: occasional}) and next if license_type&.eql?(Agent::LICENSE_TYPE_REVERSE_MAPPING['it'].to_s) && available_agents > 0
        user_record.make_agent(occasional: true)
      rescue Exception => e
        Rails.logger.error "Error while converting requesters to agent user_id:#{user_record.id} #{user_record.inspect}, #{e.message} : #{e.backtrace}"
        NewRelic::Agent.notice_error(e, {args: user_record.inspect, error_msg: e.message})
        render_custom_errors(user_record)
      end
    end
  end

  def validate_user_limit
    return if params[:user_ids].blank?
    render_base_error(I18n.t('js_translations.workspace.validation.user_max_limit',  max_users: Workspace::WORKSPACE_USER_ADDITION_LIMIT ), 400) and return if params[:user_ids]&.count > Workspace::WORKSPACE_USER_ADDITION_LIMIT
  end

  # Todo: invite agent V1 code cleanup
  def validate_agent_addition_limit
    return validate_agent_addition_limit_v1 unless current_account.invite_agents_v2_enabled?
    render_request_error(:invalid_params, 400) and return if params[:invited_agents].blank?
    agents_count = params[:invited_agents].map { |agent| agent[:email] }.count
    render_base_error(I18n.t('js_translations.workspace.validation.agent_max_limit'), 400) and return if !current_account.can_add_agents?(agents_count)
    render_base_error(I18n.t('js_translations.workspace.validation.user_max_limit',  max_users: Workspace::WORKSPACE_USER_ADDITION_LIMIT ), 400) and return if agents_count > Workspace::WORKSPACE_USER_ADDITION_LIMIT
  end

  def validate_agent_addition_limit_v1
    return if params[:invited_emails].blank?
    render_base_error(I18n.t('js_translations.workspace.validation.agent_max_limit'), 400) and return if !current_account.can_add_agents?(params[:invited_emails].count)
    render_base_error(I18n.t('js_translations.workspace.validation.user_max_limit',  max_users: Workspace::WORKSPACE_USER_ADDITION_LIMIT ), 400) and return if params[:invited_emails].count > Workspace::WORKSPACE_USER_ADDITION_LIMIT
  end

  def validate_agent_role
    return validate_agent_role_v1 unless current_account.invite_agents_v2_enabled?
    role_ids = params[:invited_agents].flat_map { |agent| agent[:roles].map { |role| role[:role_id] } if agent[:roles].present? }
    render_request_error(I18n.t('agent_import.errors.roles.empty'), 400) and return if role_ids.include?(nil)
    valid_roles = current_account.roles.where(id: role_ids, role_type: WorkspaceStrategies::Helpers::Agent.fetch('role_types'), default: true)
    invalid_role_ids = role_ids - valid_roles.ids
    return render_request_error(:invalid_list, 400, { list: invalid_role_ids }) unless invalid_role_ids.empty?
    render_request_error(I18n.t('js_translations.user_onboarding.copilot_limit_reached'), 400) unless validate_copilot_license(role_ids, valid_roles)
  end

  def validate_agent_role_v1
    agent_role_id = current_account.roles.agent_role.id
    render_request_error(:access_denied, 403) unless params.dig(:api_agent, :roles)&.all? { |role| role[:role_id] == agent_role_id }
  end

  def validate_copilot_license(role_ids, agent_roles_list)
    return true unless current_account.freddy_copilot_addon?
    copilot_ids = []
    role_ids.each do |role_id|
      role = agent_roles_list.find_by(id: role_id)
      next unless role.co_pilot_abilities?
      copilot_ids << role_id
    end
    copilot_ids_count = copilot_ids.count
    return true if copilot_ids_count.zero?
    copilot_ids_count <= current_account.available_co_pilot_count
  end

  def requester_helper(user_ids, user_licenses)
    users = []
    requesters = Account.current.contacts.where(id: user_ids)
    requesters.each { |requester| users << { requester: requester, user_licenses: user_licenses[:"#{requester.id}"]} }
    return users
  end

  def get_awaiting_approval_groups_api(agent, is_edit_page)
    member_group, observer_group, pending_leader_groups = [], [], []
    return [member_group, observer_group, pending_leader_groups] unless current_account.secret_groups_enabled? && is_edit_page
    pending_approval_mappings = agent.account.approval_module_mappings.requested.where(actionable_data: agent.user_id, actionable_type: 'Group')
    pending_groups = agent.account.groups.where(id: pending_approval_mappings.map(&:actionable_id).uniq).group_by(&:id)
    group_users = agent.agent_groups.index_by(&:group_id).transform_values { |agent_group| agent_group.observer }
    pending_approval_mappings.each do |approval_mapping|
      group = pending_groups[approval_mapping.actionable_id].first
      temp_agent = {
          id: group.id.to_s,
          value: group.name,
          text: group.name,
          restricted: group.restricted,
          approval_required: group.approval_required,
          awaiting_approval: true,
          is_leader: approval_mapping.leader_added?,
          grant_leader: approval_mapping.grant_leader?,
          approval_mapping_id: approval_mapping.id
      }
      user_array = if approval_mapping.agent_added?
                     (approval_mapping.added_agent_type == :member) ? member_group : observer_group
                   elsif approval_mapping.grant_leader?
                     group_users[group.id] ? observer_group : member_group
      end
      user_array << temp_agent
      pending_leader_groups << group.id if approval_mapping.leader_added?
    end
    [member_group, observer_group, pending_leader_groups]
  end

  def agent_group_url(group)
    edit_workspaces_agent_group_path(id: group.id, workspace_id: group.workspace_id)
  end

  def get_restricted_group_approval_action(is_leader, is_observer)
    if is_leader
      is_observer ? :observer_leader_addition : :member_leader_addition
    else
      is_observer ? :observer_addition : :member_addition
    end
  end

  def ws_creation_for_pro_enterprise?
    !Account.current.msp_account? && Account.current.plan_name.in?([:enterprise, :pro])
  end

  def ws_creation_for_non_msp?
    !Account.current.msp_account?
  end

  def anchor_class_name(selected)
    if ws_creation_for_non_msp?
      return (selected ? 'active without-count' : 'without-count')
    end
    return(selected ? 'active' : '')
  end

  def no_licenses_msg(license_type, state)
    return I18n.t('agent.active.no_licenses') if license_type == "business_agent" && state == "active"
    return I18n.t('agent.active.no_deactivated_licenses') if state == "deactivated"
    return I18n.t('agent.active.no_occasional_licenses') if state == "occasional"
    I18n.t('agent.active.no_agents')
  end

  def play_god_admin?
    current_user.privilege?(:admin_tasks, nil, options: { account_level_access: true })
  end

end
