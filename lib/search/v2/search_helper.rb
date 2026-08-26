module Search::V2::SearchHelper
  include Search::AutocompleteFallbackMethods

  TASK_SEARCH_TASKABLE_TYPES = ['Helpdesk::Ticket', 'Itil::Change', 'Itil::Problem', 'Itil::Release'].freeze

  def get_agents_and_requesters(results, agents, requesters, include_workspaces = false)
      results.each do |result|
          hsh = result.blueprint.render_as_hash(result, { view: :entity_meta_data, include_workspace_data: include_workspaces, include_contract_privilege: true })
          result.helpdesk_agent == true ? agents.push(hsh) : requesters.push(hsh)
      end
  end

  def agents_and_requesters_data(include_workspaces = false)
    agents, requesters = [], []
    # Check for both MSP types: regular MSP (:msp_plugin) and multi-account MSP (:multi_account_msp)
    @is_msp_approval_delegation = (current_account.features_included?(:msp_plugin) || current_account.features_included?(:multi_account_msp)) && !current_user.agent?
    begin
      @klasses        = ['User']
      if @is_msp_approval_delegation && current_user.department.empty?
        @search_context = :agent_autocomplete
      elsif @is_msp_approval_delegation
        @search_context = :approval_delegation_auto_complete
      else
        @search_context = :requester_autocomplete
      end
      search(user_model(include_workspaces)) do |results|
        get_agents_and_requesters(results, agents, requesters, include_workspaces)
      end
    rescue => e
      params[:q].gsub!(/\..*/,'')
      get_agents_and_requesters(results, agents, requesters, include_workspaces)
      NewRelic::Agent.notice_error(e, {:account => current_account.id} )
    end
    search_results = []
    search_results.push({ :text => I18n.t("filter_options.responder_id"), :children => agents }) unless agents.blank?
    search_results.push({ text: CustomTranslate.by_strategy('filter_options.requester'), children: requesters }) if requesters.present?
    return search_results
  end

  def user_model(include_workspaces = false)
    user_associations = include_workspaces ? [:member_workspaces] : []
    {
      'user' => { model: 'User', associations: user_associations }
    }
  end

  def agent_group_details
    params[:workspace_id] = params[:ws_id]
    groups = current_account.groups_from_cache.select { |group| agent_grp_filter_cond(group) }.first(Search::Utils::MAX_PER_PAGE)
    result = { agent_groups: [] }
    return result if groups.blank?

    result[:agent_groups] = groups.map do |group|
      {
        id: group.id,
        name: CGI.unescapeHTML(group.name)
      }
    end
    result
  end

  def construct_search_params(type:, es_params:)
    {
      account_id:   Account.current.id,
      exact_match:  false,
      current_page: @current_page,
      offset:       @offset,
      types:        [type],
      es_params:    es_params,
      request_id:   request.try(:uuid)
    }
  end

  def journey_request_fql
    inner = "requester_id:#{current_user.id} AND is_deleted:false"
    fquery = "~@all:'#{fql_escaped_search_term}' AND ".concat(Search::Fql.with_non_arch_ws_cond(inner))
    if current_account.esm_multiple_portals_itsm? &&
        current_portal.workspace_display_ids.present? &&
        !current_portal.all_workspaces_mapped?
      fquery += " AND workspace_id:#{current_portal.workspace_display_ids.join(',')}"
    end
    fquery
  end

  def journey_request_scoped_fql
    "~@all:'#{fql_escaped_search_term}'".concat(" AND #{Workspace::PermissibleQuery::JourneyRequestsGlobalSearch.build(current_user).to_s} AND is_deleted:false")
  end

  def get_task_es_param
    search_clause = "(~@all:'#{fql_escaped_search_term}' OR ~gf_blob:'#{fql_escaped_search_term}')"
    permissible = Workspace::PermissibleQuery::TasksSearch.build(current_user).to_s
    "#{search_clause} AND (#{permissible}) AND deleted:false AND #{task_search_taskable_type_fql}"
  end

  def task_search_taskable_type_fql
    "taskable_type: #{TASK_SEARCH_TASKABLE_TYPES.map { |t| "'#{t}'" }.join(', ')}"
  end

  def resolved_belongs_to_workspace_id
    @resolved_belongs_to_workspace_id ||= begin
      if params[:belongs_to_workspace_id].present?
        belongs_to_workspace_ids = params[:belongs_to_workspace_id].to_s.split(',').map(&:to_i)
        current_user.agent? ? belongs_to_workspace_ids & permissible_workspaces : belongs_to_workspace_ids
      else
        permissible_workspaces
      end
    end
  end

  def resolved_workspace_id
    @resolved_workspace_id ||= begin
      if params[:workspace_id].present?
        workspace_ids = params[:workspace_id].to_s.split(',').map(&:to_i)
        current_user.agent? ? workspace_ids & permissible_workspaces : workspace_ids
      else
        permissible_workspaces
      end
    end
  end

  def populate_workspace_criteria(workspace_ids, include_agent)
    "(belongs_to_workspace_ids:#{workspace_ids}#{' OR helpdesk_agent:true' if include_agent})"
  end

  def agent_or_request_groups_data(group, type, include_workspaces = false)
    return if include_workspaces && group.workspace.state != Workspace::ACTIVE_STATE
    group.blueprint.render_as_hash(group, { view: :entity_meta_data, include_workspace_data: include_workspaces, type: type })
  end

  def task_privilege?
    task_search_enabled? && (privilege?(:manage_tickets) || (itil_modules_enabled && [:view_problems, :view_changes, :view_releases].any? { |priv| privilege?(priv) }))
  end

  def task_search_enabled?
    Account.current.itsm_task_search?
  end

  def itil_modules_enabled
    current_account.features_included?(:itil_modules)
  end

  def fql_escaped_search_term
    @fql_escaped_search_term ||= Search::Fql.escape_term(@es_search_term)
  end
end