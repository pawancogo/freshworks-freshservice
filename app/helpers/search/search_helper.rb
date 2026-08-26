module Search::SearchHelper
	include ::Ticket::TicketsHelperMethods

	MAX_SEARCH_TERM_LENGTH = 255
	TPCR = %w[tickets problems changes releases].freeze

	def search_sort_menu
		@search_sort = @search_sort || 'relevance'
		sort_menu = ["relevance", "created_at", "updated_at"].each_with_index.map do |s, i|
						[ 	t("search.sort_by.#{s}"), send("search_#{current_filter}_path", {:term => @search_key, :search_sort => s}),
							(@search_sort.to_s == s) ]
					end

		%(	<a role="button" class="dropdown-toggle drop-right" id="sorting_dropdown" data-toggle="dropdown" href="#">
				<b>#{t("search.sort_by.#{@search_sort}")}</b>
			</a>
			#{dropdown_menu sort_menu,
			{:remote => true, 'data-loading' => "result-wrapper", 'data-loading-classes' => "sloading loading-small", 'data-type' => "script", "data-hide-before" => "#search-page-results"}}).html_safe
	end

	def search_filter_tabs(search_key)
		options = current_user && current_user.agent? ? {:"data-pjax" => "#body-container", :class => "btn"} : {:class => "btn"}
		agent_search_tabs(search_key).map do |search_tab|
			if search_tab[3]
				content_tag(:li, :class => (current_filter == search_tab[1]) ? 'active' : '') do
					link_to( search_tab[0], search_tab[2], options )
				end.to_s.html_safe
			end
		end.join
	end

	def current_filter
		return 'journey_requests' if journey_request_path?
		request.path.split('/').last
	end

	def current_filter_for_url
		return 'journeys/requests' if journey_request_path?
		request.path.split('/').last
	end

	def journey_request_path?
		request.path.include?('journeys/requests')
	end

	def agent_search_tabs(search_key)
		tabs = [
      [t('search.all_results'), 'all',
        "/search/all?term=#{CGI.escape(search_key)}", privilege?(:helpdesk_actions) || current_user.requester_with_pm_access?],
	  [t('search.clients'), 'workspaces',
	  	search_workspaces_path(term: search_key), WorkspaceStrategies::Helpers::GlobalSearch.fetch('is_rendering_allowed') && privilege?(:view_workspace)],
      [t('search.tickets'), 'tickets',
        search_tickets_path(term: search_key), privilege?(:manage_tickets)],
			[t('search.journey_requests'), 'journey_requests', search_journey_requests_path(term: search_key), privilege?(:view_journey_requests)],
			[t('search.archived_tickets'), 'archived_tickets',
				search_archived_tickets_path(term: search_key), privilege?(:manage_tickets) && Account.current.ticket_archival?],
      [t('search.problems'), 'problems',
        search_problems_path(term: search_key), check_feature_privilege?(:itil_modules, :view_problems)],
      [t('search.changes'), 'changes',
        search_changes_path(term: search_key), check_feature_privilege?(:itil_modules, :view_changes)],
      [t('search.releases'), 'releases',
        search_releases_path(term: search_key), check_feature_privilege?(:itil_modules, :view_releases)],
      [t('search.tasks'), 'tasks',
        search_tasks_path(term: search_key), Account.current.itsm_task_search? && (privilege?(:manage_tickets) || check_itil_mod_privilege)],
			[t('search.alerts'), 'alerts',
        search_alerts_path(term: search_key), check_feature_privilege?(:alert_management, :view_alerts)],
      [t('search.inventory'), 'config_items',
        search_config_items_path(term: search_key), !Account.current.itam_powered_from_device42? && check_feature_privilege?(:cmdb, :view_ci)],
      [t('search.contracts'), 'contracts',
        search_contracts_path(term: search_key), check_feature_privilege?(:contract, :view_contracts)],
      [t('search.purchase_orders'), 'purchase_orders',
        search_purchase_orders_path(term: search_key), check_feature_privilege?(:purchase_order, :view_purchase_orders)],
      [t('search.projects'), 'projects',
        search_projects_path(term: search_key), current_account.fs_or_fr_project_enabled? && (privilege?(:view_projects) || privilege?(:manage_all_projects))],
      [t('search.project_tasks'), 'project_issues',
        search_project_issues_path(term: search_key), current_account.fr_pm_enabled? && !current_user.fr_pm_access.eql?('none')],
      [t('search.solutions'), 'solutions',
        search_solutions_path(term: search_key), privilege?(:view_solutions)],
	  [t('js_translations.global_search.requested_documents.documents'), 'requested_documents',
        search_requested_documents_path(term: search_key), current_account.esm_doc_list_view? && privilege?(:view_requested_document)],
	  [t('search.devices'), 'devices',
        search_devices_path(term: search_key), Account.current.itam_powered_from_device42? && current_account.features_included?(:hardware_asset_management) && privilege?(:view_ci)],
	  [t('search.assets'), 'assets',
        search_assets_path(term: search_key), Account.current.itam_powered_from_device42? && current_account.features_included?(:hardware_asset_management) && privilege?(:view_ci)],
	  [t('search.resources'), 'resources',
        search_resources_path(term: search_key), Account.current.itam_powered_from_device42? && current_account.features_included?(:hardware_asset_management) && privilege?(:view_ci)],
	  [t('search.software_components'), 'software_models',
        search_software_models_path(term: search_key), Account.current.itam_powered_from_device42? && current_account.features_included?(:software_asset_management) && privilege?(:view_ci)],
	  [t('search.business_services'), 'business_services',
        search_business_services_path(term: search_key), Account.current.itam_powered_from_device42? && current_account.features_included?(:hardware_asset_management) && privilege?(:view_ci)],
	  [t('search.application_groups'), 'application_groups',
        search_application_groups_path(term: search_key), Account.current.itam_powered_from_device42? && current_account.features_included?(:software_asset_management) && privilege?(:view_ci)],
	  [t('search.application_components'), 'application_components',
        search_application_components_path(term: search_key), Account.current.itam_powered_from_device42? && current_account.features_included?(:software_asset_management) && privilege?(:view_ci)],
      [msp_content_change('search.requesters'), 'requesters',
        search_requesters_path(term: search_key), privilege?(:view_contacts)],
			[msp_content_change('search.departments'), 'departments',
				search_departments_path(term: search_key), privilege?(:view_department)],
			[t('search.agents'), 'agents',
				search_agents_path(term: search_key), privilege?(:view_agents)],
			[t('search.locations'), 'locations',
				search_locations_path(term: search_key) , WorkspaceStrategies::Helpers::GlobalSearch.fetch('is_rendering_allowed') && privilege?(:view_locations)]
    ]
    tabs
	end

	def check_feature_privilege?(feature, privilege)
		current_account.features_included?(feature) && privilege?(privilege)
	end

	def check_itil_mod_privilege
		current_account.features_included?(:itil_modules) && [:view_releases, :view_changes, :view_problems].any? { |priv| privilege?(priv) }
	end

	def self.get_template_name(mod, value)
		return mod if mod.eql?('journeyrequest')
		return value[:searchable_types] if Account.current.er_article_fts? && mod.eql?('article')
		"#{value[:searchable_types]}_global_search"
	end
end
