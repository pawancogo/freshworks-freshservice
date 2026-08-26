# encoding: utf-8

# All app related search data like constants, etc.
#
class Search::Utils
  MAX_PER_PAGE          = 30
  DEFAULT_PAGE          = 1
  DEFAULT_OFFSET        = 0
  SUGGEST_CARDS_SIZE    = 5
  SUGGEST_TOP_HITS      = 3
  MODULE_SEARCH         = 10
  ES_MAX_USER_GROUP_SIZE = 200
  FIELD_ID_VALUE_SEPARATOR = '::$::'
  UNASSIGNED_VALUE = '@$@$-1@$@$'
  # text filtering is not supported in list view
  SEARCH_READ_MAPPING = { custom_dropdown: 'custom_dropdown_values', nested_field: 'custom_dropdown_values', nested_child: 'custom_dropdown_values', custom_checkbox: 'custom_boolean_tags'}
  # nested field filtering is not supported in API
  SEARCH_READ_MAPPING_API = { custom_text: 'custom_dropdown_values', custom_dropdown: 'custom_dropdown_values', custom_checkbox: 'custom_boolean_tags'}

  # Query Template name to use in ES.
  #
  TEMPLATE_BY_CONTEXT   = {
    solutions_global_search:                    'solutionsGlobalSearch',
    solutions_global_search_exact:              'solutionsGlobalSearchExact',
    full_text_search_solutions:                 'fullTextSearch_solutions',
    requester_autocomplete:                     'requesterAutocomplete',
    agent_autocomplete:                         'agentAutocomplete',
    project_comment_agent_autocomplete:         'projectCommentAgentAutocomplete',
    changes_global_search:                      'changesGlobalSearch',
    changes_global_search_exact:                'changesGlobalSearchExact',
    changes_for_windows:                        'associateChangeWindowSearch',
    problems_global_search:                     'problemsGlobalSearch',
    problems_global_search_exact:               'problemsGlobalSearchExact',
    releases_global_search:                     'releasesGlobalSearch',
    releases_global_search_exact:               'releasesGlobalSearchExact',
    tasks_global_search:                      'fullTextSearch_task',
    tasks_global_search_exact:                'fullTextSearchExact',
    service_catalog_search:                     'serviceCatalogSearch',
    service_catalog_search_exact:               'serviceCatalogSearchExact',
    contracts_list_search:                      'contractListSearch',
    contracts_list_search_exact:                'contractListSearchExact',
    contracts_global_search:                    'contractsGlobalSearch',
    contracts_global_search_exact:              'contractsGlobalSearchExact',
    tickets_global_search:                      'ticketsGlobalSearch',
    tickets_global_search_exact:                'ticketsGlobalSearchExact',
    contacts_global_search:                     'contactsGlobalSearch',
    contacts_global_search_exact:               'contactsGlobalSearchExact',
    tag_autocomplete:                           'tagAutocomplete',
    add_asset_search:                           'addAssetSearch',
    add_asset_search_exact:                     'addAssetSearchExact',
    report_search:                              'reportSearch',
    report_search_exact:                        'reportSearchExact',
    merge_display_id:                           'mergeDisplayIdSearch',
    merge_subject:                              'mergeSubjectSearch',
    merge_subject_exact:                        'mergeSubjectSearchExact',
    merge_requester:                            'mergeRequesterSearch',
    portal_solutions_global_search:             'portalSolutionsGlobalSearch',
    portal_solutions_global_search_exact:       'portalSolutionsGlobalSearchExact',
    portal_tickets_global_search:               'portalTicketsGlobalSearch',
    portal_tickets_global_search_exact:         'portalTicketsGlobalSearchExact',
    portal_changes_global_search:               'portalChangesGlobalSearch',
    portal_changes_global_search_exact:         'portalChangesGlobalSearchExact',
    portal_catalog_item_search:                 'portalCatalogItemSearch',
    portal_catalog_item_search_exact:           'portalCatalogItemSearchExact',
    releases_for_changes:                       'changesAssociateReleasesSearch',
    releases_for_changes_exact:                 'changesAssociateReleasesSearchExact',
    problems_for_change:                        'changesAssociateProblemsSearch',
    problems_for_change_exact:                  'changesAssociateProblemsSearchExact',
    incidents_for_change:                       'changesAssociateTicketsSearch',
    incidents_for_change_exact:                 'changesAssociateTicketsSearchExact',
    incidents_for_problem:                      'problemsIncidentsSearch',
    incidents_for_problem_exact:                'problemsIncidentsSearchExact',
    changes_for_problems:                       'problemsAssociateChangesSearch',
    changes_for_problems_exact:                 'problemsAssociateChangesSearchExact',
    problems_solutions_search:                  'problemsSolutionsSearch',
    problems_solutions_search_exact:            'problemsSolutionsSearchExact',
    changes_for_incidents:                      'associateExistingChange',
    changes_for_incidents_exact:                'associateExistingChangeExact',
    problems_for_incident:                      'associateExistingProblem',
    problems_for_incident_exact:                'associateExistingProblemExact',
    changes_for_release:                        'releasesAssociateChangesSearch',
    changes_for_release_exact:                  'releasesAssociateChangesSearchExact',
    inactive_asset_search:                      'inactiveAssetSearch',
    inactive_asset_search_exact:                'inactiveAssetSearchExact',
    active_asset_search:                        'activeAssetSearch',
    active_asset_search_exact:                  'activeAssetSearchExact',
    assets_global_search:                       'assetsGlobalSearch',
    assets_global_search_exact:                 'assetsGlobalSearchExact',
    assets_lookup_search:                       'assetsLookupSearch',
    user_lookup_search:                         'userLookupSearch',
    canned_responses_search:                    'cannedResponsesSearch',
    ticket_template_search:                     'ticketTemplateSearch',
    scenario_automations_search:                'scenarioAutomationsSearch',
    add_child_ticket_search:                    'addChildTicketSearch',
    add_child_ticket_search_exact:              'addChildTicketSearchExact',
    merge_user_search:                          'mergeUserSearch',
    discovery_search:                           'discoverySearch',
    discovery_search_exact:                     'discoverySearchExact',
    mobile_ticket_search:                       'mobileTicketSearch',
    portal_related_articles:                    'portalRelatedArticles',
    incidents_for_project:                      'projectsAsssociateIncidentsSearch',
    incidents_for_project_exact:                'projectsAsssociateIncidentsSearchExact',
    changes_for_project:                        'projectsAsssociateChangesSearch',
    changes_for_project_exact:                  'projectsAsssociateChangesSearchExact',
    workflows_on_update:                        'workflowsOnUpdate',
    workflows_on_create:                        'workflowsOnCreate',
    filter_workflow_events:                     'filterWorkflowEvents',
    departments_global_search:                  'departmentGlobalSearch',
    departments_global_search_exact:            'departmentGlobalSearchExact',
    agents_global_search:                       'agentsGlobalSearch',
    agents_global_search_exact:                 'agentsGlobalSearchExact',
    filtered_ticket_search:                     'filteredTicketSearch',
    filtered_ticket_search_exact:               'filteredTicketSearchExact',
    software_application:                       'softwareApplicationSearch',
    software_application_exact:                 'softwareApplicationSearchExact',
    filter_asset_api:                           'filterAssetApi',
    approval_delegation_auto_complete:           'approvalDelegationModeUserAutoComplete',
    departments_auto_complete:                   'departmentAutoComplete',
    search_ticket_api:                           'searchTicketApi',
    purchase_orders_global_search:                'purchaseOrderSearch',
    purchase_orders_global_search_exact:          'purchaseOrderSearchExact',
    saas_product:                                'saasProductSearch',
    name_auto_complete:                            'nameAutoComplete',
    search_contact_api:                         'searchContactApi',
    cross_field_search:                         'crossFieldSearch',
    full_text_search:                           'fullTextSearch',
    archive_tickets_global_search:              'archiveTicketsGlobalSearch',
    archive_tickets_global_search_exact:        'archiveTicketsGlobalSearchExact',
    portal_archive_tickets_global_search:       'portalArchiveTicketsGlobalSearch',
    portal_archive_tickets_global_search_exact: 'portalArchiveTicketsGlobalSearchExact',
    filtered_archive_ticket_search:             'filteredArchiveTicketSearch',
    filtered_archive_ticket_search_exact:       'filteredArchiveTicketSearchExact',
    fullTextSearch:                             'fullTextSearch',
    locations_global_search:                    'fullTextSearch_locations',
    workspaces_global_search:                   'fullTextSearch_workspaces',
    journeyrequest:                             'fullTextSearch',
    journeyrequestactivity:                     'fullTextSearch',
    journey:                              'fullTextSearch',
    requested_documents_global_search:          'fullTextSearch_requested_documents'
  }

  # Parent ID to be used for routing.
  #
  PARENT_BASED_ROUTING = {
    'Helpdesk::Note'                    => :notable_id,
    'Helpdesk::Archived::Note'          => :notable_id,
    'Itil::Note'                        => :notable_id,
    'Catalog::RequestedItem'            => :service_request_id,
    'Catalog::Archived::RequestedItem'  => :service_request_id
  }

  SEARCH_LOGGING = {
    all:      1,
    request:  2,
    response: 3
  }

  # TODO Ember app
  # MQ_TEMPLATES_MAPPING = [
  #   #[document name, account.features?(:feature_name), user privilege, klasses]
  #   ['ticketsGlobalSearch', nil, :manage_tickets, ['Helpdesk::Ticket']]
  # ]

  # TEMPLATE_MAPPING_TO_FEATURES = Hash[*MQ_TEMPLATES_MAPPING.map { |i| [i[0], i[1]] }.flatten]

  # TEMPLATE_MAPPING_TO_PRIVILEGES = Hash[*MQ_TEMPLATES_MAPPING.map { |i| [i[0], i[2]] }.flatten]

  # TEMPLATE_TO_CLASS_MAPPING = Hash[*MQ_TEMPLATES_MAPPING.map { |i| [i[0].underscore.to_sym, i[3]] }.flatten(1)]

  # MQ_TEMPLATES = MQ_TEMPLATES_MAPPING.map(&:first)
  # MQ_CONTEXTS  = ['spotlight']
  # MQ_SPOTLIGHT_SEARCH_LIMIT = 3
  # MQ_MAX_LIMIT = 10   # Can increase when Search service increases the limit on their end

  def self.exact_match?(search_term)
    search_term.present? and (search_term.start_with?('<', '"') && search_term.end_with?('>', '"'))
  end

  def self.extract_term(search_term, exact_match = false)
    # Removing <>/"" if exact match
    term = (exact_match ? search_term.to_s.gsub(/^<?"?|"?>?$/, '').squish : search_term)

    # Removing tags and spl chars from ends
    # check if we need .html_safe here or not
    ActionController::Base.helpers.strip_tags(term).gsub(/^\*|\*$/, '').squish
  end

  # Returns partial/exact match template
  #
  def self.template_context(context, exact_match, locale = nil)
    template_key = (exact_match ? "#{context}_exact" : context).to_sym
    template_key = context unless TEMPLATE_BY_CONTEXT.has_key?(template_key)
    template_key
  end

  def self.get_template_id(context, exact_match, locale = nil)
    template_key = template_context(context, exact_match, locale)
    Search::Utils::TEMPLATE_BY_CONTEXT[template_key]
  end

  def self.build_freshquery(query_data, operator = "OR")
    # query_data expects {group_id: [4, 5], agent_id: 7} and operator to build
    # freshquery as "group_id: 4 OR group_id: 5 OR agent_id: 7"
    # In case of group_id, If expected result includes NULL then value array should contains 0 ie {group_id: [0, 4, 5] } implies result data should contains group_id 4, 5 or NULL
    query_pairs = query_data.each_with_object([]) do |(k, v), result|
      optimized_query = build_optimize_condition(k, Array.wrap(v), operator)
      next if optimized_query.blank?
      result.concat( optimized_query )
    end
    query_pairs.join(" #{operator} ")
  end

  def self.extract_workspace_ids(workspace_ids)
    return unless workspace_ids
    workspace_ids.split(",").map(&:to_i)
  end

  private

  # Method build condition with the lesser data, given groups and left group
  def self.build_optimize_condition(key, values, operator = 'OR')
    return handle_blank_group if key.eql?(:group_id) && values.blank?
    return handle_blank_workspace if key.eql?(:workspace_id) && values.blank?
    return build_direct_match(key, values) unless optimize_group_negation?(key, values)

    res_groups = remaining_groups_for_negation(values)
    return ["-group_id:-1"] if res_groups.blank?

    condition = build_negated_group_condition(key, res_groups, operator)

    ["(#{condition})"]
  end

  def self.handle_blank_group
    ["group_id:-1"]
  end

  def self.handle_blank_workspace
    ["workspace_id:-1"]
  end

  def self.build_direct_match(key, values)
    values.map { |id| "#{key}:#{id}" }
  end

  def self.optimize_group_negation?(key, values)
    key.eql?(:group_id) && values.size > ES_MAX_USER_GROUP_SIZE &&
      (Account.current.groups_from_cache.size < 2 * values.size)
  end

  def self.remaining_groups_for_negation(values)
    Account.current.groups_from_cache.map(&:id).insert(0, 0) - values
  end

  def self.build_negated_group_condition(key, res_groups, operator)
    operator = operator.eql?('OR') ? 'AND' : 'OR'
    condition = res_groups.map { |id| "-#{key}:#{id}" }.join(" #{operator} ")
    condition << " #{operator} -group_id:null" if res_groups.include?(0)
    condition
  end

    def self.wrap_paginate(result_set, page_number, es_offset, total_entries)
      Search::V2::PaginationWrapper.new(result_set, { page: page_number,
                                          from: es_offset,
                                          total_entries: total_entries })
    end
end
