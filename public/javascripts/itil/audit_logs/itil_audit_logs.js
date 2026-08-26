jQuery(function($){
	
	// Journey-related entity types
	var JOURNEY_ENTITY_TYPES = ['journey', 'phase', 'activity', 'stakeholder'];

	window.auditLogs = {
		current_page: 1,
		next_page_token: '',
		sidepane: $('#modal_task_container'),
		pagination_dropdown: $('#audit_pages'),
		pagination_btns: $('.prev_page, .next_page'),
		audit_table: $('#audit_logs_wrapper'),
		prev_page_btn: $('.prev_page'),
		next_page_btn: $('.next_page'),
		audit_pagination: $('.audit_pagination'),
		loading: $('.sloading.loading-block'),
		reset_filters: $('.reset_filters'),
		timeline_sidepane_loader: $('#show-timeline-details-modal .loader-content'),
		log_details_content: $('#show-timeline-details-modal .timeline-content'),
		log_details_error: $('#show-timeline-details-modal .timeline-error'),
		log_details_container: $('#show-timeline-details-modal .timeline-container'),
		timeline_sidepane: null,
		config_type_map: {
			'data_archival': 'archival',
			'closure_rules_ticket': 'ws_closure_rules_ticket',
			'closure_rules_problem': 'ws_closure_rules_problem',
			'esign_settings': 'esign_settings'
		},
		object_type: {
			'account': '/account',
			'agent': '/agents/#{id}',
			'requester': '/itil/requesters/#{id}',
			'user': '/itil/requesters/#{id}',
			'group': '/admin/agent_groups/#{id}',
			'plans&billing': '/subscription',
			'change_field': '/admin/templates/form_fields#change_fields',
			'change_lifecycle': '/admin/change_management',
			'sandbox_job': '/admin/sandbox',
			'sla_policy': '/admin/sla_policies/#{id}/edit', // retaining older flow until flag cleanup.
			'ticket_sla_policy': '/admin/sla_policies/#{id}/edit',
			'change_sla_policy': '/admin/change_sla_policies/#{id}/edit',
			'problem_sla_policy': '/admin/problem_sla_policies/#{id}/edit',
			'ticket_workflow': '/admin/ticket_automators/#{id}',
			'problem_workflow': '/admin/problem_automators/#{id}',
			'change_workflow': '/admin/change_automators/#{id}',
			'release_workflow': '/admin/release_automators/#{id}',
			'configitem_workflow': '/admin/asset_automators/#{id}',
			'ittask_workflow': '/admin/task_automators/#{id}',
			'applicationuser_workflow': '/admin/application_user_automators/#{id}',
			'workspace': '/a/admin/workspaces/#{id}/edit',
      'portal': "/admin/portal/#{id}/template",
			'ola_policy': '/admin/ola_policies/#{id}/edit',
			'oncall': '/a/admin/itom/oncall-schedules/#{id}',
			'service_health': '/admin/itom/service-health-status/#{id}/edit',
			'contact_field': '/admin/user_fields',
			'user_field_group': '/admin/user_fields',
			'itil_department':'/itil/departments/#{id}',
			'departmentformfield': '/admin/department_fields',
			'catalog_item':'/catalog/items/#{id}/edit',
			'catalog_category': '/catalog/items',
			'cmdb_applicationformfield': '/admin/application_fields',
			'pom_purchaseorderformfield': '/admin/purchase_order_fields',
			'data_export': '--',
			'itil_requestergroup': '/admin/requester_groups/#{id}/edit',
			'statemachine_stateflow': '/admin/change_management/#{id}',
			'credential': '/admin/credentials',
			'scenarioautomation': '/admin/scenario_automations/#{id}/edit',
			'itil_vendorformfield': '/admin/vendor_fields/#{id}/edit',
			'document_template': '/a/admin/document-templates/#{id}/edit',
			'emailconfig': '/admin/email_configs/#{id}/edit',
			'itil_formtemplate': '/admin/ticket_templates/#{id}/edit',
			'project': '/a/project_management/ws/#{id}',
			'csat_surveytrigger': '/a/admin/surveys?current_tab=triggers',
			'cmdb_contracttype': '/cmdb/contract_type_fields/#{id}/edit',
			'businesscalendar': '/admin/business_calendars/#{id}/edit',
			'sr_multi_lingual': '/a/admin/catalog-items/manage-translation',
			'csat_survey': '/a/admin/surveys/#{id}/edit',
			'data_archival': '/a/admin/data-archival',
			'scoreboardlevel': '/admin/gamification',
			'scoreboardrating': '/admin/gamification',
			'itil_vendor': '/itil/vendors/#{id}',
			'prioritymatrix': '/admin/priority_matrices',
			'role': '/a/admin/roles/#{id}/edit',
			'cmdb_finance_depreciation': '/cmdb/finance',
			'itil_product': '/itil/products/#{id}',
			'cmdb_location': '/cmdb/locations/#{id}/edit',
			'cmdb_relationshiptype': '/cmdb/relationship_types',
			'closure_rules_ticket': '/admin/closure_rules#ticket_closure',
			'closure_rules_problem': '/admin/closure_rules#problem_closure',
			'esign_settings': '/admin/document-templates/esign-settings',
			'shared_field': '/admin/service-catalog/shared-fields',
			'freshworkssupport': '/agents',
			'alertformfield': '/b/ws/#{id}/admin/itom/alert-field-manager',
			'ticket_assignment_policy': '/a/admin/policies-rules/ticket-assignment-policy/#{id}/edit',
			'risk_profile': '/admin/change-risk-policies/#{id}/edit-risk-profile',
			'risk_policy': '/admin/change-risk-policies/#{id}/edit-policy',
			'journey': '/b/admin/journey-configs/#{id}/board/activities',
			'phase': '/b/admin/journey-configs/#{id}/board/activities',
			'activity': '/b/admin/journey-configs/#{journey_id}/phases/#{phase_id}/activities/#{id}/basic-details',
			'stakeholder': '/b/admin/journey-configs/#{id}/board/activities',
			'checklist_template': '/admin/checklist/#{id}/show'
		},
		workspace_pages: ['change_field', 'change_lifecycle', 'sla_policy', 'ticket_sla_policy', 'change_sla_policy', 'problem_sla_policy', 'ticket_workflow',
			'problem_workflow', 'change_workflow', 'release_workflow', 'configitem_workflow', 'ittask_workflow', 'applicationuser_workflow', 'ola_policy', 'group',
			'sandbox_job', 'oncall', 'credential', 'document_template', 'csat_surveytrigger','scenarioautomation', 'itil_formtemplate', 'admin_cannedresponses_response', 'businesscalendar', 'sr_multi_lingual', 'csat_survey', 'closure_rules_ticket', 'closure_rules_problem', 'esign_settings', 'itil_requestergroup', 'ticket_assignment_policy'],
		react_workspace_pages: ['shared_field', 'risk_profile', 'risk_policy', 'service_health', 'checklist_template'],
		audit_objects: [
			{id: '--', text: I18n.t('js_translations.audit_logs.event_types.all_changes')},
			{id: 'account', text: I18n.t('js_translations.audit_logs.event_types.account')},
			{id: 'agent,workspace_privilege', text: I18n.t('js_translations.audit_logs.event_types.agent')},
			{id: 'change_field,change_lifecycle', text: I18n.t('js_translations.audit_logs.event_types.change_config')},
			{id: 'group', text: I18n.t('js_translations.audit_logs.event_types.group')},
			{id: 'plans & billing', text: I18n.t('js_translations.audit_logs.event_types.plansandbilling')},
			{id: 'sandbox_job', text: I18n.t('js_translations.audit_logs.event_types.sandbox')},
			{id: 'sla_policy', text: I18n.t('js_translations.audit_logs.transformer.object_type.sla_policy')},
			{id: 'workflow', text: I18n.t('js_translations.audit_logs.transformer.object_type.workflow')},
			{id: 'ola_policy', text: I18n.t("js_translations.audit_logs.transformer.object_type.ola_policy")},
			{id: 'workspace', text: I18n.t('js_translations.audit_logs.transformer.object_type.workspace')},
			{id: 'oncall', text: I18n.t('js_translations.audit_logs.transformer.object_type.oncall')},
			{id: 'contact_field,user_field_group', text: I18n.t('js_translations.audit_logs.transformer.object_type.contact_field')},
			{id: 'itil_department', text: window.mspEnabled ? I18n.t("js_translations.audit_logs.transformer.object_type.msp_department") : I18n.t("js_translations.audit_logs.transformer.object_type.itil_department") },
			{id: 'departmentformfield', text: window.mspEnabled ? I18n.t("js_translations.audit_logs.transformer.object_type.msp_departmentformfield") : I18n.t("js_translations.audit_logs.transformer.object_type.departmentformfield") },
			{id: 'catalog_category,catalog_item,sr_multi_lingual', text: I18n.t('js_translations.audit_logs.transformer.object_type.service_catalog')},
			{id: 'cmdb_applicationformfield', text: I18n.t("js_translations.audit_logs.transformer.object_type.cmdb_applicationformfield")},
			{id: 'pom_purchaseorderformfield', text: I18n.t("js_translations.audit_logs.transformer.object_type.pom_purchaseorderformfield")},
			{id: 'data_export', text: I18n.t('js_translations.audit_logs.transformer.object_type.data_export')},
			{id: 'itil_requestergroup', text: window.mspEnabled ? I18n.t("js_translations.audit_logs.transformer.object_type.msp_requestergroup") : I18n.t("js_translations.audit_logs.transformer.object_type.itil_requestergroup")},
			{id: 'statemachine_stateflow', text: I18n.t('js_translations.audit_logs.transformer.object_type.statemachine_stateflow')},
			{id: 'itil_vendorformfield', text: I18n.t('js_translations.audit_logs.transformer.object_type.itil_vendorformfield')},
			{id: 'emailconfig', text: I18n.t('js_translations.audit_logs.transformer.object_type.emailconfig')},
			{id: 'freshworkssupport', text: I18n.t('js_translations.audit_logs.transformer.object_type.freshworkssupport')},
			{id: 'credential', text: I18n.t('js_translations.audit_logs.transformer.object_type.credential')},
			{id: 'document_template', text: I18n.t('js_translations.audit_logs.transformer.object_type.document_template')},
			{id: 'checklist_template,checklist_template_mapping', text: I18n.t('js_translations.audit_logs.transformer.object_type.checklist_template')},
			{id: 'project', text: I18n.t('js_translations.audit_logs.transformer.object_type.project')},
			{id: 'csat_surveytrigger', text: I18n.t('js_translations.audit_logs.transformer.object_type.csat_surveytrigger')},
			{id: 'scenarioautomation', text: I18n.t('js_translations.audit_logs.transformer.object_type.scenarioautomation')},
			{id: 'admin_cannedresponses_response', text: I18n.t('js_translations.audit_logs.transformer.object_type.admin_cannedresponses_response')},
			{ id: 'itil_formtemplate', text: I18n.t('js_translations.audit_logs.transformer.object_type.itil_formtemplate') },
			{ id: 'cmdb_contracttype', text: I18n.t('js_translations.audit_logs.transformer.object_type.cmdb_contracttype') },
			{ id: 'itil_emailnotification', text: I18n.t('js_translations.audit_logs.transformer.object_type.itil_emailnotification') },
			{ id: 'businesscalendar', text: I18n.t('js_translations.audit_logs.transformer.object_type.businesscalendar')},
			{ id: 'csat_survey', text: I18n.t('js_translations.audit_logs.transformer.object_type.csat_survey')},
			{ id: 'data_archival', text: I18n.t('js_translations.audit_logs.transformer.object_type.data_archival')},
			{ id: 'itil_delegation', text: I18n.t('js_translations.audit_logs.transformer.object_type.itil_delegation')},
			{id: 'leaderboard', text: I18n.t('js_translations.audit_logs.transformer.object_type.leaderboard')},
			{id: 'prioritymatrix', text: I18n.t('js_translations.audit_logs.transformer.object_type.prioritymatrix')},
			{ id: 'itil_vendor', text: I18n.t('js_translations.audit_logs.transformer.object_type.itil_vendor') },
			{ id: 'cmdb_finance_depreciation', text: I18n.t('js_translations.audit_logs.transformer.object_type.cmdb_finance_depreciation') },
			{ id: 'role', text: I18n.t('js_translations.audit_logs.transformer.object_type.role')},
			{ id: 'itil_product', text: I18n.t('js_translations.audit_logs.transformer.object_type.itil_product') },
			{id: 'cmdb_location', text: I18n.t('js_translations.audit_logs.transformer.object_type.cmdb_location')},
			{ id: 'cmdb_relationshiptype', text: I18n.t('js_translations.audit_logs.transformer.object_type.cmdb_relationshiptype') },
			{id: 'closure_rules_ticket', text: I18n.t('js_translations.audit_logs.transformer.object_type.closure_rules_ticket')},
			{id: 'closure_rules_problem', text: I18n.t('js_translations.audit_logs.transformer.object_type.closure_rules_problem')},
			{id: 'esign_settings', text: I18n.t('js_translations.audit_logs.transformer.object_type.esign_settings')},
			{ id: 'shared_field', text: I18n.t('js_translations.audit_logs.transformer.object_type.shared_field') },
			{ id: 'alertformfield', text: I18n.t('js_translations.audit_logs.transformer.object_type.alertformfield') },
			{id: 'assignment_policy', text: I18n.t('js_translations.audit_logs.transformer.object_type.assignment_policy')},
			{ id: 'service_health', text: I18n.t('js_translations.audit_logs.transformer.object_type.service_health_status') },
			{id: 'risk_profile', text: I18n.t('js_translations.audit_logs.transformer.object_type.risk_profile')},
			{id: 'risk_policy', text: I18n.t('js_translations.audit_logs.transformer.object_type.risk_policy')}
		],
		date_preset: [
			{id: 'today', text: I18n.t("js_translations.audit_logs.date_ranges.today")},
			{id: 'yesterday', text: I18n.t("js_translations.audit_logs.date_ranges.yesterday")},
			{id: 'week', text: I18n.t("js_translations.audit_logs.date_ranges.this_week")},
			{id: 'month', text: I18n.t("js_translations.audit_logs.date_ranges.this_month")},
			{id: 'quarter', text: I18n.t("js_translations.audit_logs.date_ranges.this_quater")},
			{id: 'range', text: I18n.t('js_translations.audit_logs.set_custom_range')}
		],
		object_state_meta: {
			'user': {
				'forgotten': {
					hasBadge: true,
					badgeText: I18n.t('js_translations.audit_logs.agent.states.forgotten'),
				},
				'deactivated': {
					hasBadge: true,
					badgeText: I18n.t('js_translations.audit_logs.agent.states.deactivated'),
				},
				'merged_user': {
					hasBadge: true,
					badgeText: I18n.t('js_translations.audit_logs.agent.states.deactivated'),
				},
			}
		},
		globalWorkspaceId: 1,
		primaryWorkspaceId: 2,
		filter_value : {
			requester: {},
			agent: {}
		},
		user_fields_sub_level_options: [
			{id: 'contact_field', text: I18n.t("js_translations.audit_logs.event_types.contact_field")},
			{id: 'user_field_group', text: I18n.t("js_translations.audit_logs.event_types.user_field_group")}
		],
		workflowAutomatorSubLevelOptions: [
			{id: 'workflows', text: I18n.t("js_translations.audit_logs.event_types.workflows")},
			{id: 'subflows', text: I18n.t("js_translations.audit_logs.event_types.subflows")}
		],
		// Types that require hitting a sub-level endpoint to populate the "Name" dropdown.
		// Note: `service_health_status` is the API level for Service Health status selection.
		subLevelFieldEvents: ['agent,workspace_privilege' ,'group','sla_policy','change_field,change_lifecycle', 'workflow', 'ola_policy', 'requester', 'oncall', 'service_health', 'service_health_status', "contact_field,user_field_group", "data_export", 'credential', 'catalog_category,catalog_item,sr_multi_lingual', 'document_template', 'workflows', 'subflows', 'assignment_policy', 'risk_profile', 'risk_policy'].concat(JOURNEY_ENTITY_TYPES),

    getAuditLogs: function (params, reset){
			// disable next page btn on every ajax call
			this.next_page_btn.addClass('disabled');
			this.deleteUnwantedParams(params);
			// canShowWorkspaceFilter was set in audit_logs/index.html.erb
			if(!window.canShowWorkspaceFilter && window.multiWorkspaceMode) {
				var workspaceId = {'workspace_display_id': window.currentWorkspace.id};
				if(params) {
					params = $.extend(params, workspaceId);
				} else {
					params = workspaceId;
				}
			}
			
			if (params && params['type'] === 'leaderboard') {
 			   params['type'] = "{scoreboardlevel,scoreboardrating}";
			}

			var url = params == undefined ? API_V2_PATH + '/audit_logs/fetch' : API_V2_PATH + '/audit_logs/fetch' + "?" + $.param(params);
			privateApiAjax({
				url: url,
				type: 'GET',
				dataType: 'JSON',
				success: $.proxy(function(res){
					$('#apply_filters').removeClass('disabled');
					this.pagination_dropdown.removeClass('disabled');
					this.loading.hide();

					if(res.next_page_token != null){
						this.next_page_btn.removeClass('disabled');
					}
					// reset is triggered when filters are applied
					if(reset){
						// reset table and pagination
						$('.audit_page').remove();
						this.audit_pagination.addClass('hide');
						this.pagination_dropdown.children().remove();
						this.current_page = 1;
						this.next_page_token = res.next_page_token || null;
						this.handlePrevPageBtn(this.current_page-1);

						// filtered data
						if(res.data.length != 0){
							this.handlePagesAndPagination(res.data);
							this.audit_pagination.removeClass('hide');
						}

						// no data from API
						if(res.data.length == 0){
							this.audit_table.find('table.table-content').append($('<tbody class="audit_page no_data" />').append($(JST['itil/audit_logs/table_body']({obj: null, type: 'info'}))));
							$(window).off('.stickyTableHeader');
							return false;
						}
					}else{
						// NOTE: if there was a 500 error remove error page and proceed
						$('.audit_page.no_data').remove();
						if(res.data.length != 0){
							this.handlePagesAndPagination(res.data);
							this.audit_pagination.removeClass('hide');
							this.next_page_token = res.next_page_token || null;
							this.handlePrevPageBtn(this.current_page-1);
						}

					}
				},this),
				error: $.proxy(function(){
					this.next_page_btn.removeClass('disabled');
					this.pagination_dropdown.removeClass('disabled');
					$('#apply_filters').removeClass('disabled');
					this.loading.hide();

					var audit_pages = $('.audit_page');
					audit_pages.addClass('hide');
					audit_pages.filter('.no_data').remove();

					this.handlePrevPageBtn(this.current_page-1);
					this.audit_table.find('table.table-content').append($('<tbody class="audit_page no_data" />').append(HBSUtils.getTemplates('audit_log').log_errors({no_data: true})));
					$(window).off('.stickyTableHeader');
				},this)
			});
		},
		handlePagesAndPagination: function (data){
			var table = this.audit_table.find('table.table-content');
			table.append($('<tbody class="audit_page" />').attr('data-id', this.current_page));

			for(var i = 0; i < data.length; i++){
				if(data[i].changes && ItilUtil.protoJSONStringify(data[i].changes.length) > 0 && ItilUtil.protoJSONStringify(data[i].changes.length) != undefined){
					var row = $(JST['itil/audit_logs/table_body']({obj: this.preProcessData(data[i]), type: 'data', can_show_workspace: window.canShowWorkspaceFilter, globalWorkspaceId: this.globalWorkspaceId, mspEnabled: window.mspEnabled}));
					table.find('.audit_page[data-id="'+ this.current_page +'"]').append(row);
				}
			}

			this.pagination_dropdown.append('<option>'+this.current_page+'</option>').select2('val', this.current_page).select2({minimumResultsForSearch: -1});

			if(this.current_page == 1){
				this.pagination_dropdown.addClass('disabled');
			}else{
				this.pagination_dropdown.removeClass('disabled');
			}

			$('.audit_page').not('[data-id="'+this.current_page+'"]').addClass('hide');
			this.current_page += 1;
			this.resizeTableHeader();
			var header, offset, tableOffsetTop;
			$(window).on('scroll.stickyTableHeader', function() {
				header = $('#audit_logs_wrapper thead');
				offset = $(this).scrollTop();
				tableOffsetTop = $('table').offset().top;
				header.toggleClass('fixed', offset >= tableOffsetTop);
			});
			$(window).on('resize.stickyTableHeader', this.resizeTableHeader);
		},
		showUrl: function showUrl(data) {
			if (data.actor_name === 'System') {
				// Don't link to System profile page.
				return false;
			}
			return data.actor_id && data.actor_type == 0;
		},
		processIPAddress: function processIPAddress(data) {
			if (data.actor_name === 'System') {
				// Mask IP address of System.
				return 'System';
			}
			return data.ip_address || '-';
		},
		getWhatChanged: function getWhatChanged(object_type, object_state) {
			var object_meta = this.object_state_meta['user'];

			if(object_type === 'agent' || object_type === 'user') {
				return object_meta[object_state];
			}
			throw new Error('Unhandled Object Type');
		},
		hasWhatChangedUrl: function hasWhatChangedUrl(data) {
			if((data.object_name === 'System' && data.object_state === 'requester') || data.object_state === 'merged_user'){
				return false
			}
			return data.is_object_linkable;
		},
		// Plain-text sanitize for audit table cells (API may embed HTML/script in change summaries).
		// Prefer DOMPurify when available (same library used elsewhere); strip *all* tags/attrs.
		sanitizeAuditTableCellText: function(val) {
			if (typeof ItilUtil !== 'undefined' && typeof ItilUtil.sanitiseAuditLogContent === 'function') {
				return ItilUtil.sanitiseAuditLogContent(val);
			}
			// Fallback (should be rare): keep behavior consistent if itil-utils isn't loaded.
			if (val == null) return '';
			var div = document.createElement('div');
			div.textContent = String(val);
			return div.innerHTML;
		},
		preProcessData:	function (data){
			// TODO
			// data.object_name === 'System' && data.object_state === 'requester'
			// This log --Requester as a system-- should not come at all from Backend, adding this condition
			// as a workaround from UI, please remove ((data.object_name === 'System' && data.object_state === 'requester') once it is fixed
			// Task : FS-133088
			var object_type = I18n.t('js_translations.audit_logs.transformer.object_type.'+ data.object_type) || '-' ;
			if (data.object_type === 'itil_department') {
				object_type = window.mspEnabled ? I18n.t("js_translations.audit_logs.transformer.object_type.msp_department") : I18n.t("js_translations.audit_logs.transformer.object_type.itil_department");
			}
			if (data.object_type === 'data_export') {
				// need to add translation and this can be handed without any specific checks
				object_type = I18n.t("js_translations.audit_logs.transformer.object_type.data_export")
			}
			if (data.object_type === 'departmentformfield') {
				object_type = window.mspEnabled ? I18n.t("js_translations.audit_logs.transformer.object_type.msp_departmentformfield") : I18n.t("js_translations.audit_logs.transformer.object_type.departmentformfield");
			}
			else if (data.object_type === 'itil_requestergroup') {
				object_type = window.mspEnabled ? I18n.t("js_translations.audit_logs.transformer.object_type.msp_requestergroup") : I18n.t("js_translations.audit_logs.transformer.object_type.itil_requestergroup");
			} if(data.object_type === 'document_template') {
				object_type = I18n.t('js_translations.sandbox.document_template.name');
			}
			var descriptionText = '-';
			if (data.changes && data.changes.length !== 0) {
				var rawDesc = Array.isArray(data.changes[0]) ? data.changes[0][0] : data.changes[0];
				descriptionText = this.sanitizeAuditTableCellText(rawDesc);
			}
			var result = {
				time: data.time != undefined ? data.time : '-',
				ip: this.processIPAddress(data),
				action: data.action || '-',
				action_type: data.color_flag,
				description: descriptionText,
				performer_id: data.actor_id || '-',
				performer_name: data.actor_name ? this.sanitizeAuditTableCellText(data.actor_name) : '-',
				freshworks_support_label: data.freshworks_support_label || '',
				has_performer_url: this.showUrl(data),
				has_what_changed_url: this.hasWhatChangedUrl(data),
				object_name: this.sanitizeAuditTableCellText(data.object_name || '-'),
				object_url: this.genLink(data) || '-',
				object_type: object_type,
				object_original_type: data.object_type,
				details: data.changes,
				object_id: data.object_id,
				view_log: data.view_log,
				workspace: data.workspace,
				assumed_identity_actor_id: data.ori_actor_id,
				assumed_identity_actor_name: this.sanitizeAuditTableCellText(data.ori_actor_name)
			};
			if((data.object_type === 'agent' || data.object_type === 'user')) {
				result.columnMetaData = {
					whatChanged: this.getWhatChanged(data.object_type, data.object_state)
				};
			}
			return result;
		},
		genLink: function(data){
			var type = data.object_type;
			var id = data.object_id;
			var url = null;
			if(type === 'agent' && data.object_state === 'requester') {
				url = this.object_type['requester'].fs_interpolate(data.object_user_id != undefined ?
						{ id: data.object_user_id } : '');
			}
			else if(type === 'catalog_item') {
				url =  this.object_type[type].fs_interpolate(id != undefined ? { id: data.object_display_id } : '');
			}
			else if (type === 'admin_cannedresponses_response' || type === 'itil_emailnotification') {
				url = data.object_url;
			}
			else if (type === 'activity') {
				// Activity URL: /b/admin/journey-configs/{journey_id}/phases/{phase_id}/activities/{activity_id}/basic-details
				var journeyId = data.journey_id;
				var phaseId = data.phase_id;
				var activityId = id; // activity_id from object_id
				if (journeyId != undefined && phaseId != undefined && activityId != undefined) {
					url = this.object_type[type] ? this.object_type[type].fs_interpolate({ journey_id: journeyId, phase_id: phaseId, id: activityId }) : '';
				}
			}
			else if (['phase', 'stakeholder'].includes(type)) {
				// Use journey_id for phase and stakeholder to link to journey's board/activities page
				var journeyId = data.journey_id;
				url = this.object_type[type] ? this.object_type[type].fs_interpolate(journeyId != undefined ? { id: journeyId } : '') : '';
			}
			else {
				url = this.object_type[type] ? this.object_type[type].fs_interpolate(id != undefined ? { id: id } : '') : '';
			}
			if(url && (this.workspace_pages.indexOf(type) != -1 || this.react_workspace_pages.indexOf(type) != -1)) {
				var workspaceId = data.workspace.workspace_id;
				if (type === 'group' && workspaceId === this.globalWorkspaceId) {
					workspaceId  = this.primaryWorkspaceId;
				}
				var urlPrefix = this.react_workspace_pages.indexOf(type) !== -1 ? '/b/ws/' : '/ws/';
				return urlPrefix + workspaceId + url;
			}
			return url;
		},
		addToolTip: function(elements, toolTipDir, toolTipDistance) {
			var current_element;
			elements.each(function(i,e){
				current_element = $(e);
				if(current_element[0].scrollWidth > current_element[0].offsetWidth) {
					current_element.addClass('tooltip');
					current_element.attr({
						"data-offset": toolTipDistance,
						"data-original-title": current_element.text()
					});
				} else {
					current_element.removeClass('tooltip');
				}
			});
		},
		invokePlugins: function(){
			// invoke date range picker
			var date_pickers_for = {
				filter: ['#audit_date_range','#modal_task_container'],
				export: ['#audit_export_date_range', '#audit_export_modal']
			}

			_.each(date_pickers_for, function(el){
				$(el[0]).bootstrapDaterangepicker({
					minDate: moment().subtract(179, 'days').toDate(),
					maxDate: moment().startOf('day').toDate(),
					format: getDateFormat("filter_format"),
					dateLimit: {
						days: 89
					},
					buttonClasses: ['btn'],
					applyClass: 'btn-primary',
					showDropdowns: false,
					parentEl: el[1]
				});
			});

			$('#audit_export_modal .range_inputs, #modal_task_container .range_inputs').append('<p class="date_range_warning"><i class="ficon-info_icon"></i>'+ I18n.t("js_translations.common.calendar.max_limit") +'</p>');

			// destroy month, year selector
			setTimeout(function(){
				$('.select2-container.monthselect, .select2-container.yearselect').select2('destroy');
			});
		},
		// Builds a moment in the user's IANA zone for a given filter date string
		// and time-of-day. The date string format matches the daterangepicker's
		// `filter_format` (per account, e.g. "DD MMM, YYYY"). moment-timezone applies
		// the correct DST offset for that specific date automatically. Falls back
		// to plain moment when zone or moment-timezone is unavailable.
		momentInUserZone: function(dateString, hours, minutes, seconds){
			var dateFmt = (typeof getDateFormat === 'function') ? getDateFormat('filter_format') : 'MM/DD/YYYY';
			var fmt = dateFmt + ' HH:mm:ss';
			var stamp = $.trim(dateString) + ' ' + hours + ':' + minutes + ':' + seconds;
			if (window.userTzName && moment.tz) {
				return moment.tz(stamp, fmt, window.userTzName);
			}
			return window.userTzOffset != null
				? moment.utc(stamp, fmt).utcOffset(window.userTzOffset, true)
				: moment(stamp, fmt);
		},

		// Current moment in the user's zone.
		userNow: function(){
			if (window.userTzName && moment.tz) {
				return moment.tz(window.userTzName);
			}
			return window.userTzOffset != null ? moment().utcOffset(window.userTzOffset) : moment();
		},
		genDateRange: function(range_type, custom_range, type){
			// convert unix to timestamp - set param in unix function call
			// moment.unix().format("MM/DD/YYYY HH:mm");
			var date_range = {};

			if(range_type == ''){
				return date_range;
			}

			var now = this.userNow();
			switch(range_type){
				case 'today':
					date_range = { 'from_timestamp': now.clone().startOf('day').unix(), 'to_timestamp': now.clone().unix() };
					break;
				case 'yesterday':
					date_range = { 'from_timestamp': now.clone().subtract(1, 'day').startOf('day').unix(), 'to_timestamp': now.clone().subtract(1, 'day').endOf('day').unix() };
					break;
				case 'week':
					date_range = { 'from_timestamp': now.clone().subtract(6, 'day').startOf('day').unix(), 'to_timestamp': now.clone().unix() };
					break;
				case 'month':
					date_range = { 'from_timestamp': now.clone().subtract(29, 'day').startOf('day').unix(), 'to_timestamp': now.clone().unix() };
					break;
				case 'quarter':
					date_range = { 'from_timestamp': now.clone().subtract(89, 'day').unix(), 'to_timestamp': now.clone().unix() };
					break;
				default:
					custom_range = custom_range.split(' - ');
					if (custom_range.length < 2) {
						custom_range = custom_range[0].split('-');
					}
					corrected_end_date = this.getCorrectedEndRange($.trim(custom_range[1]), type);
					corrected_start_date = this.getCorrectedStartRange($.trim(custom_range[0]), $.trim(custom_range[1]), type);
					date_range = {
						from_timestamp: corrected_start_date,
						to_timestamp: corrected_end_date
					};
					break;
			}

			return date_range;
		},
		// Returns the unix timestamp for 00:00:00 of `start_date` in the user's zone,
		// using the DST-correct offset for that specific date.
		getCorrectedStartRange: function(start_date, end_date, type){
			var start_d = this.momentInUserZone(start_date, 0, 0, 0);
			var end_d   = this.momentInUserZone(end_date, 23, 59, 59);
			var diffInDays = start_d.diff(end_d, 'days');
			var isEndToday = end_d.isSame(this.userNow(), 'day');

			if (Math.abs(diffInDays) >= 89) {
				return isEndToday
					? this.userNow().subtract(89, 'day').unix()
					: end_d.subtract(89, 'day').endOf('day').unix();
			}
			return start_d.unix();
		},
		// Returns the unix timestamp for 23:59:59 of `date` in the user's zone,
		// or the current moment if the user picked today. The backend is responsible
		// for extending this to 23:59:59.999 ms so the upstream (ms-precision,
		// inclusive `<=`) comparison captures the full final second of the day.
		getCorrectedEndRange: function(date, type){
			var nowInUserZone = this.userNow();
			var endOfDay = this.momentInUserZone(date, 23, 59, 59);
			if (endOfDay.isSame(nowInUserZone, 'day')) {
				return nowInUserZone.unix();
			}
			return endOfDay.unix();
		},
		handlePrevPageBtn: function(page){
			if(page <= 1){
				this.prev_page_btn.addClass('disabled');
			}else{
				this.prev_page_btn.removeClass('disabled');
			}
		},
		getFilters: function(){
			var filters = {}, self = this;
			$('#filter_form').serializeArray().each(function(e,i){
				if(e.value != ''){
					if(e.name === 'name') {
						/*
							if the type ('What Changed?') dropdown value is 'User Fields' and 
							sub level (name) dropdown value should be set to 'type' dropdown value and 
							setting the value for 'name' dropdown should be skipped
							Note: This will be retained back while we try to prepoulate these value in export modal
						*/
						if(self.isUserFieldType(filters.type)) {
							filters.type = e.value;
						} else {
							filters[e.name] = [auditLogs.getFilterTypeValue(filters.type)+'_id', e.value];
						}
					} else {
						filters[e.name] = e.value;
					}
				}
				if(e.name === 'name' && self.configTypes(filters.type)) {
					var configType = self.configTypes(filters.type);
					filters.type = '_config'
					filters[e.name] = ['config_type_name', configType];
				}
			});
			// extend and adding other filters
			var date_range = this.genDateRange(filters.date || '', filters.date_range || '', 'filter');
			$.extend(filters, date_range);

			delete filters.authenticity_token;
			return filters;
		},
		getFilterTypeValue: function(filterType) {
			var filterTypeMap = {
				"change_field,change_lifecycle": "change_lifecycle",
				"agent,workspace_privilege": "agent",
				"oncall": "schedule",
				// Keep `type=service_health` but submit the selected id as `service_health_status_id`
				// (expected final params: type=service_health&service_health_status_id=...&workspace_display_id=...)
				"service_health": "service_health_status",
				"catalog_category,catalog_item,sr_multi_lingual": "catalog_item"
			};
			return filterTypeMap[filterType] || filterType;
		},
		configTypes: function(type){
			return this.config_type_map[type] || null;
		},
		resetForm: function(form){
			form.get(0).reset();
			form.find('input.custom_select, select.audit_ws_dropdown').val('').trigger('change');
			form.find('label.error').remove();
		},
		getWorkspaceDropdownOption: function() {
			privateApiAjax({
				url: API_V2_PATH+'/users/'+window.current_user_id+'/workspaces',
				type: 'GET',
				success: $.proxy(function(response){
					var workspaceOptions = response.workspaces;
					// wsAccountData was set in shared/_header.html.erb
					if(window.wsAccountData.has_global_settings_access) {
						workspaceOptions.unshift({
							name: I18n.t('js_translations.global'),
							id: 1,
							preferences: null,
							workspace_logo: '/assets/workspace/global-settings-icon.svg'
						});
					}
					$('#audit_export_workspace, #audit_workspace').append(HBSUtils.getTemplate("workspace/dropdown_options")({workspaceOptions: workspaceOptions}))
					ItilUtil.redefineWsSelect2("#audit_export_workspace");
					ItilUtil.redefineWsSelect2("#audit_workspace");
				})
			});
		},
		isUserFieldType: function(type) {
			return type === "contact_field,user_field_group";
		},
		attachEvents: function(){

			$(document).on('submit', '#audit_export_form', function(e){
				e.preventDefault();
			});

			$(document).on('hidden', '#audit_export_modal', $.proxy(function(e){
				this.resetForm($('#audit_export_form'));
				$("#audit_export_event_name").removeData("filterValue");
				this.export_clear_filters.addClass('disabled');
			}, this));

			$(document).on('click', '#audit_export_modal-submit', $.proxy(function(e){
				e.preventDefault();
				if(jQuery('#audit_export_modal form').valid()){
					var isExportEverything = $("#export-everything").is(":checked");
					var export_submit = $('#audit_export_modal-submit');
					var date_range;
					var data = {
						"since": '',
						"before": '',
						"webhook": false,
						"filters": {}
					}
					if(!window.canShowWorkspaceFilter && window.multiWorkspaceMode) {
						data.filters.workspace_display_id = [window.currentWorkspace.id.toString()];
					}
					if(isExportEverything) {
						date_range = this.genDateRange("quarter", "", 'export');
						data.since = date_range.from_timestamp * 1000;
						data.before = date_range.to_timestamp * 1000;
					} else {
						date_range = this.genDateRange($('#audit_export_date_selector').val(), $('#audit_export_date_range').val(), 'export');
						data.since = date_range.from_timestamp * 1000;
						data.before = date_range.to_timestamp * 1000;
						var types = $('#audit_export_event_type').val();
						var	actor = $('#audit_export_performed_agent').val();
						var	workspace = $('#audit_export_workspace').val();
						if(types !== '' && types !== '--'){
							data.filters["type"] = types.split(',');
							var	name = $('#audit_export_event_name').val();
							var nameAttr = $('#audit_export_event_name').attr('name');
							if(name !== '' && nameAttr === 'name') {
								if(this.isUserFieldType(types)) {
									data.filters.type = name.split(',');
								} else {
									data.filters[this.getFilterTypeValue(types)+'_id'] = name.split(",");
								}
							}
							if(nameAttr === 'name' && this.configTypes(data.filters.type)){
								var configType = this.configTypes(data.filters.type)
								data.filters.type = ['_config'];
								data.filters['config_type_name'] = [configType];
							}
							if(name !== '' && nameAttr === 'source') {
								data.filters['source'] = name.split(",");
							}
						}
						if(actor !== '' && actor !== '--') {
							data.filters["actor"] = [actor];
						}
						if(window.canShowWorkspaceFilter && workspace != '' && window.multiWorkspaceMode) {
							data.filters["workspace_display_id"] = [workspace];
						}
					}

					export_submit.addClass('btn-disabled');
					privateApiAjax({
						url: API_V2_PATH + '/audit_logs/export',
						type: 'POST',
						dataType: 'json',
						data: ItilUtil.jsonStringifyWrapper(data),
						success: $.proxy(function(res){
							$('#audit_export_modal').modal('hide');
							toastr.info(I18n.t("js_translations.audit_logs.export_email"));
							this.resetForm($('#audit_export_form'));
							export_submit.removeClass('btn-disabled');
						}, this),
						error: $.proxy(function(err){
							// reset form on error
							this.resetForm($('#audit_export_form'));
							toastr.error(I18n.t("js_translations.common.something_went_wrong"));
							export_submit.removeClass('btn-disabled');
						}, this)
					});
				}

				return false;
			}, this));

			$(document).on('change', '#audit_date_selector, #audit_export_date_selector', $.proxy(function(e){
				e.preventDefault();
				var is_date_range = e.target.value != "range";
				var date_range_dom;
				if(e.target.id == "audit_export_date_selector"){
					date_range_dom = $('#audit_export_date_range');
				}else{
					date_range_dom = $('#audit_date_range');
				}

				date_range_dom.toggleClass('hide', is_date_range);
				if(!is_date_range){
					date_range_dom.trigger('click');
					date_range_dom.addClass('required');
				}else{
					$('.audit_logs_index .daterangepicker').hide();
					date_range_dom.removeClass('error required');
					date_range_dom.next().remove();
				}
			}, this));

			$(document).on('click', '#clear_filters, #export_clear_filters', $.proxy(function(e){
				e.preventDefault();
				$(e.target).addClass('disabled');
				var isTypeExport = $(e.target).attr("type") == "export";
				if(isTypeExport) $('#audit_export_modal-submit').addClass('btn-disabled');
				this.resetForm(isTypeExport ? $('#audit_export_form') : $('#filter_form'));
			}, this));

			$(document).on('click', '.reset_filters', $.proxy(function(e){
				e.preventDefault();
				this.resetForm($('#filter_form'));
				$('#apply_filters').trigger('click');
				this.reset_filters.addClass('hide');
				this.clear_filters.addClass('disabled');
			}, this));

			this.pagination_dropdown.on('change', $.proxy(function(e){
				var target_val = $(e.target).val();
				var target_table = $('[data-id="'+ target_val +'"]');
				this.audit_table.find('.audit_page').removeClass('hide').not(target_table).addClass('hide');
				this.handlePrevPageBtn(target_val);
				// enable next page btn on dropdown change
				this.next_page_btn.removeClass('disabled');
			}, this));

			$(document).on('change', 'input.custom_select, select.audit_ws_dropdown', $.proxy(function(e){
				if($(e.target).val() != ""){
					if($(e.target).parents('form').is('#audit_export_form')) {
						this.export_clear_filters.removeClass('disabled');
						$('#audit_export_modal-submit').removeClass('btn-disabled');
					} else {
						this.clear_filters.removeClass('disabled');
					}
				}
			}, this));

			$(document).on('change', 'input#audit_event_type, input#audit_export_event_type, input#audit_event_sub_type, input#audit_export_event_sub_type',  $.proxy(function(e){
				var selectedValue = $(e.target).val();
				var isFilterEvent = e.target.id === 'audit_event_type' || e.target.id === 'audit_export_event_type';
				var formId = (e.target.id === 'audit_event_type' || e.target.id === 'audit_event_sub_type') ? '#auditlogs-filters' : '#audit_export_modal';
				if(window.isSubflowsEnabled){
					var $level2Filter = $(formId + ' .level-2');
					var $level3Filter = $(formId + ' .level-3');
					if(isFilterEvent) {
						$level2Filter.addClass('hide');
						$level3Filter.addClass('hide');
						$level2Filter.find('input, select').val('');
					}
					$level3Filter.toggleClass('ml16', !$level2Filter.hasClass('hide'));
				}
				var nameDropdownId = (e.target.id === 'audit_event_type' || e.target.id === 'audit_event_sub_type') ? '#audit_event_name' : '#audit_export_event_name';
				var element = $(nameDropdownId)
				if(element.length){
					element.attr('name', selectedValue === 'data_export' ? 'source' : 'name');
				}
				if($(e.target).val() !="" && this.subLevelFieldEvents.indexOf(selectedValue) >=0 ) {
					var dropdownData = [
						{ id: nameDropdownId, placeholder: I18n.t('js_translations.audit_logs.filters.select_name') },
					];
					var apiLevel = this.getFilterTypeValue(selectedValue);
					$('.event-type-loading').removeClass('hide'); 
					this.getDropdownValues(dropdownData, apiLevel);
				} else {
					var $nameDropdown = $(nameDropdownId);
					$nameDropdown.parent().addClass('hide');
					$nameDropdown.val('').trigger('change');
				}

				var $journeyNameContainer = $(formId + ' .span12').has('#audit_journey_name');
				if(JOURNEY_ENTITY_TYPES.indexOf(selectedValue) !==-1) {
					$journeyNameContainer.removeClass('hide');
				} else {
					$journeyNameContainer.addClass('hide');
					$('#audit_journey_name').val('').trigger('change');
				}

				$("#show-banner-info").addClass('hide');
				if(window.canShowAuditDisplayBanner && selectedValue === "plans & billing") {
					jQuery("#show-banner-info").removeClass('hide').fsBanner({
						content: I18n.t('js_translations.audit_banner_msg', {ubx_audit_logs_url: 'https://' + window.orgDomain + '/subscriptions/'+ window.subUrl + '/details' }),
						type: 'info',
						canClose: false
						});
				}
				// Remove this banner code after six months it went to prod , Need to be removed after July 2025
				var canShowLogWarning = ['catalog_category,catalog_item,sr_multi_lingual', 'document_template'].includes(selectedValue);
				var $logEntriesUnavailableInfo = isFilterEvent ? jQuery('#log-entries-unavailable-filter-info') : jQuery('#log-entries-unavailable-export-info');
				if(canShowLogWarning) {
					$logEntriesUnavailableInfo.removeClass('hide').fsBanner({
						content: I18n.t('js_translations.audit_logs.log_entries_unavailable'),
						type: 'warning',
						canClose: false
					});
				} else {
					$logEntriesUnavailableInfo.addClass('hide');
				}
			}, this));
			$(document).on('click', "#audit_export_modal input[type='radio']", $.proxy(function(e){
				if($(e.target).val() === 'custom') {
					var isValueSelected = false;
					$('#audit_export_form').serializeArray().each(function(e,i) {
						if(e.name != 'authenticity_token' && e.value != '') {
							isValueSelected = true;
							return false;
						}
					});
					if(!isValueSelected && $('#audit_export_date_selector').val() ==='') {
						$('#audit_export_modal-submit').addClass('btn-disabled');
					}
					$('#audit_export_date_selector').addClass('required');
					$('#audit_export_form').removeClass('hide');
				} else {
					$('#audit_export_modal-submit').removeClass('btn-disabled');
					$('#audit_export_form').addClass('hide');
					$('#audit_export_date_selector').removeClass('required');
				}
			}, this));

			$(document).on('click', '#export_audit_logs', $.proxy(function(e){
				// prefill export dropdown values with filter values if filter applied
				var $filterDataValue = $('#applied_filter_data').val();
				var self = this;
				this.filter_value.agent = $('#audit_performed_agent').select2('data');
				this.filter_value.requester = $('#audit_event_name').select2('data');
				var transformFilterDataToPrepopulate = function(filterData) {
					var contactFieldType = ['contact_field', 'user_field_group'];
					if(contactFieldType.includes(filterData.type)) {
						/* 
							To prepopulate the dropdown value of 'What Changed?' and sub level dropdown with filter data, we are doing the below 
							1. Setting value for the sub level field with 'What Changed?' dropdown value.
						 	2. Setting value for 'What Changed?' dropdown with its real value
							We are doing this since we altered those field values while applying the filter
						*/
						filterData.name = ['', filterData.type];
						filterData.type = contactFieldType.join(',');
					}
				}
				if(this.filter_value.agent){
					$("#audit_export_performed_agent").select2('data', this.filter_value.agent);
				}
				if(this.filter_value.requester){
					setTimeout(function() {
						$("#audit_export_event_name").select2('data', self.filter_value.requester);
					});
				}
				if($filterDataValue!='' && $filterDataValue!='{}') {
					var filterData = JSON.parse($filterDataValue);
					transformFilterDataToPrepopulate(filterData);
					for (var property in filterData) {
						if(property === "name") {
							$('#audit_export_form').find('[name="'+property+'"]').data('filterValue', filterData.name[1]);
						} else {
							$('#audit_export_form').find('[name="'+property+'"]').val(filterData[property]).trigger('change');
						}
					}
					$('.audit_logs_index .daterangepicker').hide();
					$('#audit_export_date_selector').addClass('required');
					$('#export-custom').prop('checked', true);
					$('#audit_export_form').removeClass('hide');
				} else {
					$('#export-everything').prop('checked', true);
					$('#audit_export_form').addClass('hide');
					$('#audit_export_modal-submit').removeClass('btn-disabled');
					$('#audit_export_date_selector').removeClass('required');
				}
				
			}, this));

			$(document).on('click', '#apply_filters', $.proxy(function(e){
				if($('#filter_form').valid()){
					$(e.target).addClass('disabled');
					this.loading.show();
					$('.audit_page').addClass('hide');

					var filters = this.getFilters();
					var is_filters_empty = _.isEmpty(filters);
					// reset next page token to initial state
					this.next_page_token = '';
					$('#applied_filter_data').val(ItilUtil.jsonStringifyWrapper(filters));
					this.getAuditLogs(filters, true);
					$('.ficon-close-pane').trigger('click');

					this.reset_filters.toggleClass('hide', is_filters_empty);
				}
			}, this));

			this.pagination_btns.on('click', $.proxy(function(e){
				e.preventDefault();
				var target = $(e.target);
				var prev_page = parseInt(this.pagination_dropdown.select2('val')) - 1;
				var next_page = parseInt(this.pagination_dropdown.select2('val')) + 1;
				var audit_pages = $('.audit_page');
				var date_input = $('#applied_filter_data');

				if(target.is('.prev_page')){
					this.next_page_btn.removeClass('disabled');

					if(prev_page <= 1){
						this.prev_page_btn.addClass('disabled');
					}

					if(prev_page != 0){
						this.pagination_dropdown.select2('val', prev_page);
						audit_pages.removeClass('hide').not('[data-id="'+ prev_page +'"]').addClass('hide');
					}
				}

				if(target.is('.next_page')){
					if(next_page >= 2){
						this.prev_page_btn.removeClass('disabled');	
					}

					if(audit_pages.filter('[data-id="'+ next_page +'"]').length != 0){
						audit_pages.removeClass('hide').not('[data-id="'+ next_page +'"]').addClass('hide');
						this.pagination_dropdown.select2('val', next_page);
						this.addToolTip($('.audit_page:not(.hide) .changed-log a'), "below", 7);
						this.addToolTip($('.audit_page:not(.hide) .agent-link'), "above", -7);
					}else{
						this.next_page_btn.addClass('disabled');
						if(this.next_page_token != null){
							this.getAuditLogs($.extend(date_input.val() != '' ? JSON.parse(date_input.val()) : {}, {next_page_token: this.next_page_token}), false);
							audit_pages.addClass('hide');
							this.loading.show();
							this.pagination_dropdown.addClass('disabled');
							return;
						}
					}
				}
			}, this));
			$(document).on('click','#view-details', function(ev) {
				auditLogs.log_details_container.hide();
				auditLogs.log_details_content.empty();
				auditLogs.log_details_error.empty();
				$('#pageless-loader').remove();
				auditLogs.timeline_sidepane_loader.show();
				var currentLog = $(ev.target).data('details');
				var logDetails = JSON.parse(currentLog.details);
				$("#sidepane-link").click();
				auditLogs.timeline_sidepane = $('#show-timeline-details-modal-content');
				if(currentLog.view_log) {
					auditLogs.showWorkflowLog(currentLog);
				} else {
					var isWorklowLog = currentLog.object_original_type.indexOf('workflow') != -1;
					var mainContent = Array.isArray(logDetails[0]) ? logDetails[0][0] : logDetails[0];
					var newActivity = {
						created_at: currentLog.time,
						content: isWorklowLog ? logDetails[0].toLowerCase() + ' <span class="wf-name">' + currentLog.object_name + '</span>' : mainContent,
						sub_contents: logDetails.slice(1),
						child_sub_contents: currentLog.object_original_type == "admin_cannedresponses_response" || currentLog.object_original_type == 
						"itil_formtemplate" || currentLog.object_original_type == "itil_requestergroup" || currentLog.object_original_type == "scenarioautomation" || 
						currentLog.object_original_type == "csat_surveytrigger" || currentLog.object_original_type == "csat_survey" ||
						currentLog.object_original_type == "activity" ? auditLogs.getChildSubContents(logDetails.slice(1)) : [],
						customActivityClass: currentLog.object_original_type == "csat_surveytrigger" || currentLog.object_original_type == "csat_survey" ||
						currentLog.object_original_type == "activity"
					};
					if(isWorklowLog) {
						newActivity = $.extend(newActivity, {actor: {id: currentLog.performer_id, name: currentLog.performer_name}});
					};
					auditLogs.addTimelineViewContent(newActivity);
					auditLogs.timeline_sidepane_loader.hide();
				}
				auditLogs.log_details_container.show();
			});
			$(document).on('click', '#show-timeline-details-modal button.close', $.proxy(function(e){
				if(this.timeline_sidepane.hasClass('pagelessContainer')) {
					this.timeline_sidepane.removeClass('pagelessContainer').off('.pageless');
				}
			}, this));
			$(document).on('click','.reload-page', function(e){
				window.location.reload();
			});
			$(document).on('click','tbody:not(.no_data)', function(e){
				$('tr.selected-log').removeClass('selected-log');
				$(e.target).parents('tr').addClass('selected-log');
			});
		},
		getChildSubContents: function(data){
			let res = [];
			data.forEach((item1)=>{
				let output = {};
				if(item1.length > 1){
					output.heading = item1[0][0],
					output.content= []
					item1.slice(1).forEach((item)=>{
						let innerObj = {};
						if(item.length > 1){
							innerObj.heading = item[0],
							innerObj.content = item.slice(1)
						}else{
							innerObj.heading = item[0],
							innerObj.content = []
						}
						output.content.push(innerObj)
					})
				}else{
					output.heading = item1[0]
					output.content = []
				}
				res.push(output)
			});
			// Adding these flags because we need custom behaviour here
			res[res.length-1].last = true;
			if(res[res.length-2]) res[res.length-2].second_last = true;

			return res
		},
		showWorkflowLog: function(currentLog) {
			var logDetails = JSON.parse(currentLog.details);
			var addInitialData = true;
			var initialLog = {
				created_at: currentLog.time,
				content: logDetails[0].toLowerCase()+' <span class="wf-name">'+currentLog.object_name+'</span>',
				sub_contents: logDetails.slice(1),
				actor: {
					id: currentLog.performer_id,
					name: currentLog.performer_name,
				},
			};

			this.timeline_sidepane.addClass('pagelessContainer');
			this.timeline_sidepane.pageless({
				url: API_V2_PATH + '/audit_logs/workflow_log?workflow_id='+ currentLog.object_id,
				container: '#show-timeline-details-modal-content',
				dataType: "json",
				callAfterError: true,
				params: {
					start_token: null
				},
				complete: function(res, settings){
					// hide loader after pageless init, pageless loader will take precedence
					auditLogs.timeline_sidepane_loader.hide();
					//if the response is not null, handle data 
					if(res) {
						// If we activate a worflow from draft mode without changing any nodes, we need to show side pane data at initial call even it returns empty response. Handled using addInitialData flag.
						if(res.length || addInitialData){
							var worflowLogs = res;

							// including data from details column in table into timeline view 
							if(addInitialData){
								worflowLogs.unshift(initialLog);
								addInitialData = false;
							}
							
							// unbinding pageless if there is no more logs available to show using start_token from response
							var last_item = worflowLogs.last();
							settings.params.start_token = last_item.start_token;
							if (!last_item.start_token){
								auditLogs.timeline_sidepane.off('.pageless');
							}
							
							//adding all the data in timeline view
							_.each(worflowLogs, function(data, i){
								auditLogs.addTimelineViewContent(data);
							});
                            
                            // To view more output data for parser node logs
							if(auditLogs.log_details_content.find('.parser-timeline').length > 0){
							   auditLogs.hideParserContent();
							}

						// if returns empty array as response in second call on scroll down
						} else {
							auditLogs.handleTimelineViewError();
						}
					// service down handling, if returns null as response
					} else {
						auditLogs.handleTimelineViewError();
					}
					
				},
				// service down 500 handling
				error: function() {
					auditLogs.handleTimelineViewError();
				}
			});
		},
		handleTimelineViewError: function() {
			this.timeline_sidepane_loader.hide();
			this.timeline_sidepane.off('.pageless');
			// if there is no logs already there in side pane, show error container 
			if(!this.timeline_sidepane.find('.activity-log').length){
				this.showError(true);
			}else{
				// if there are some logs already present in side pane, show error banner at bottom
				this.showError(false);
			}
		},
		showError: function(showErrorContainer) {
			this.log_details_error.append(HBSUtils.getTemplates('audit_log').log_errors({no_data: showErrorContainer}));
		},
		addTimelineViewContent: function(activityLog) {
			this.log_details_content.append(HBSUtils.getTemplates('audit_log').log_details(activityLog));
		},

		hideParserContent: function () {
            var elm = this.log_details_content.find('.parser-timeline'), length;
            elm.each(function () {
                length = 0;
                $(this).find('.sub-activity').each(function () {
                    if (length <= 200) {
                        length += $(this).height();
                    }
                });
                $(this).readmore({
                    selector: '#show-timeline-details-modal .timeline-content .parser-timeline',
                    collapsedHeight: length + 10,
                    moreLink: '<a href="#">' + I18n.t('js_translations.readmore.view_more') + '</a>',
                    lessLink: '<a href="#">' + I18n.t('js_translations.readmore.hide') + '</a>'
                });

            });
        },
		invokeSidePaneAndEvents: function(){
			this.sidepane.html($(JST['itil/audit_logs/audit_filters']({can_show_workspace: window.canShowWorkspaceFilter})));
			this.clear_filters = $('#clear_filters');
			this.export_clear_filters = $('#export_clear_filters');
			this.filter_data = $('#applied_filter_data');

			$(document).on("keydown", function(e) {
				if((e.which || e.keyCode) === ItilUtil.KEYS.ESC && $('.modal_task_container.active').length != 0){
					$('.modal-backdrop').fadeOut();
					$('.audit_logs_index .daterangepicker').hide();
				}
			});

			$(document).on('click', '.ficon-close-pane, #hide_filter', $.proxy(function(e){
				e.preventDefault();
				var target = $(e.target);
				var slide_obj = ($("html").attr("dir") === "rtl") ? {"left": "-330px"} : {"right": "-330px"};
				$('#audit_filter_backdrop').fadeOut();
				$('.top_nav').css('pointer-events','initial');
				this.sidepane.animate(slide_obj, { duration: 500, complete: $.proxy(function(){
					this.handleClearFilters();
				}, this)});
				this.sidepane.removeClass('active');
				$('#scroll-to-top').show();
				$('body').removeClass('filter-open');
			}, this));

			$(document).on('click', '#audit_sidepane', $.proxy(function(e){
				e.preventDefault();
				var slide_obj = ($("html").attr("dir") === "rtl") ? {"left": "0"} : {"right": "0"};
				var backdrop = $('#audit_filter_backdrop');

				if(backdrop.length){
					backdrop.fadeIn();
					$('.top_nav').css('pointer-events','none');
				}else{
					$("#inner .leftcontent").append("<div class='modal-backdrop' id='audit_filter_backdrop'></div>");
					$('.top_nav').css('pointer-events','none');
					$('#audit_filter_backdrop').fadeIn();
				}

				this.sidepane.animate(slide_obj, { duration: 500, complete: $.proxy(function(){
					this.handleClearFilters();
				}, this)});
				this.sidepane.addClass('active');
				$('#scroll-to-top').hide();
				$('body').addClass('filter-open');
			}, this));
		},
		deleteUnwantedParams(filterdata) {
			if(filterdata) {
				delete filterdata.date;
				delete filterdata.date_range;
				if(filterdata.actor === '--') {
					delete filterdata.actor;
				}
				if(filterdata.type === '--') {
					delete filterdata.type;
				}
			}
		},
		handleClearFilters: function(){
			var filter_data_empty = this.filter_data.val() == '';
			var filter_data_empty_json = this.filter_data.val() == '{}';

			if(filter_data_empty || filter_data_empty_json){
				this.clear_filters.addClass('disabled');
				this.clear_filters.trigger('click');
			}

			if(!filter_data_empty && !filter_data_empty_json){
				this.clear_filters.removeClass('disabled');
			}
		},
		initDropdowns: function(){
			window.canShowWorkspaceFilter && this.getWorkspaceDropdownOption();
			var agentDropdownData = [
				{ id: '#audit_performed_agent', placeholder: I18n.t('js_translations.audit_logs.filters.select_user')},
				{ id: '#audit_export_performed_agent', placeholder: I18n.t('js_translations.audit_logs.filters.select_user')},
			];
			this.getDropdownValues(agentDropdownData, 'actor');

			if(showChangeModule === false){
				this.audit_objects = this.audit_objects.filter(function(obj) { return obj.id !== 'change_field,change_lifecycle'});
			}
			if(isOncallEnabledForCurrentAccount === false || (window.currentWorkspace.template_type !== 'it' && !window.canShowWorkspaceFilter)){
				this.audit_objects = this.audit_objects.filter(function (obj) {
					return obj.id !== 'oncall'
				});
			}
			// Remove this if block while cleaning up old_sandbox temp flag
			if(notOldSandbox === false){
				this.audit_objects = this.audit_objects.filter(function (obj) {
					return obj.id !== 'contact_field,user_field_group'
				});
			}
			if(surveyTrigger == false) {
				this.audit_objects = this.audit_objects.filter(function(obj) { return obj.id !== 'csat_surveytrigger'});
			}
			if(projectAuditLogs === false) {
				this.audit_objects = this.audit_objects.filter(function(obj) { return obj.id !== 'project'});
			}
			if(surveyAuditLog == false) {
				this.audit_objects = this.audit_objects.filter(function(obj) { return obj.id !== 'csat_survey'});
			}
			if(sharedFieldsAuditLog == false) {
				this.audit_objects = this.audit_objects.filter(function(obj) { return obj.id !== 'shared_field'});
			}
			if(assignmentPolicyAuditLog == false) {
				this.audit_objects = this.audit_objects.filter(function(obj) { return obj.id !== 'assignment_policy'});
			}
			if(checklistTemplateAuditLog == false) {
				this.audit_objects = this.audit_objects.filter(function(obj) { return obj.id !== 'checklist_template,checklist_template_mapping'});
			}
			if (!isShmHealthStatusEnabled || !isPoweredFromD42) {
				this.audit_objects = this.audit_objects.filter(function(obj) { return obj.id !== 'service_health'});
      }  
			if(changeRiskManagementAuditLog == false) {
				this.audit_objects = this.audit_objects.filter(function(obj) { return obj.id !== 'risk_profile' && obj.id !== 'risk_policy';});
			}

			var journeyObjects = JOURNEY_ENTITY_TYPES.map(function(type) {
				return {id: type, text: I18n.t('js_translations.audit_logs.transformer.object_type.' + type)};
			});
			this.audit_objects = this.audit_objects.concat(journeyObjects);
			var dropdowns = [
				{ id: '#audit_date_selector', placeholder: I18n.t('js_translations.audit_logs.filters.select_date'), type: 'date_preset' },
				{ id: '#audit_export_date_selector', placeholder: I18n.t('js_translations.audit_logs.filters.select_date'), type: 'date_preset' },
				{ id: '#audit_event_type', placeholder: I18n.t('js_translations.audit_logs.filters.select_what_changed'), type: 'audit_objects' },
				{ id: '#audit_export_event_type', placeholder: I18n.t('js_translations.audit_logs.filters.select_what_changed'), type: 'audit_objects' },
			];

			var journeyDropdownData = [
				{ id: '#audit_journey_name', placeholder: I18n.t('js_translations.audit_logs.filters.select_journey_name')}
			];
			this.getDropdownValues(journeyDropdownData, 'journey_name_channel');
			
			// Hide Journey Name dropdown initially
			$('#auditlogs-filters .span12').has('#audit_journey_name').addClass('hide');

			var dropdownAttributes;
			_.each(dropdowns, function(obj){
				dropdownAttributes = {
					allowClear: true,
					data: auditLogs[obj.type],
					placeholder: obj.placeholder
				};
				if(obj.id == '#audit_date_selector'){
					dropdownAttributes['minimumResultsForSearch'] = -1;
				}
				$(obj.id).select2(dropdownAttributes);
			});
		},
		getFilterLevel2LabelValues: function(eventType) {
			if(eventType === 'agent') {
				return I18n.t('js_translations.audit_logs.filters.agent_name');
			} else if(eventType === 'data_export'){
				return I18n.t('js_translations.audit_logs.filters.module_name');
			}
			return I18n.t('js_translations.audit_logs.filters.name');
		},
		getDropdownValues: function(dropdownData, eventType) {
			var dropdownValues = [];
			var $loadingIcon = $('.event-type-loading');
			let params = 'level='+eventType;
			var formId = dropdownData[0].id == '#audit_export_event_name' ? '#audit_export_form' : '#auditlogs-filters';
			if(!window.canShowWorkspaceFilter) {
				params += '&workspace_display_id='+window.currentWorkspace.id;
			}
			if(eventType == 'requester'){
				this.setDropdownValues(dropdownData, [], eventType);
				var level2Label = window.mspEnabled ? I18n.t('js_translations.audit_logs.filters.contact_name') : I18n.t('js_translations.audit_logs.filters.requester_name');
				$(formId + ' .level-3').removeClass('hide').find('label').text(level2Label);
				$loadingIcon.addClass('hide');
			} else if(this.isUserFieldType(eventType)) {
				// Set options for sub level dropdown of 'What Changed?' when the type is 'contact_field,user_field_group'
				dropdownValues = this.user_fields_sub_level_options;
				dropdownData[0].placeholder = I18n.t('js_translations.audit_logs.filters.select_type');
				this.setDropdownValues(dropdownData, dropdownValues, eventType);
				this.showNestedDropdown(eventType, dropdownValues, dropdownData);
				$(formId + ' .level-3 label').text(I18n.t('js_translations.audit_logs.filters.type'));
				$loadingIcon.addClass('hide');
			} else if(window.isSubflowsEnabled && eventType === 'workflow') {
				dropdownValues = this.workflowAutomatorSubLevelOptions;
				dropdownData[0].id = formId === '#audit_export_form' ? '#audit_export_event_sub_type' : '#audit_event_sub_type'
				dropdownData[0].placeholder = I18n.t('js_translations.audit_logs.filters.select_type');
				this.setDropdownValues(dropdownData, dropdownValues, eventType);
				this.showNestedDropdown(eventType, dropdownValues, dropdownData);
				$(formId + ' .level-2 label').text(I18n.t('js_translations.audit_logs.filters.type'));
				$loadingIcon.addClass('hide');
			}
			else{
				var workspaceId = (formId === '#audit_export_form' && window.canShowWorkspaceFilter) ? ($('#audit_export_workspace').val() || window.currentWorkspace.id) : window.currentWorkspace.id;
				var self = this;
				const eventTypeMap = {
					service_health_status: {
						url: '/ams/service-health-statuses?workspace_id=' + workspaceId,
						onSuccess: function(res) {
							if (res.service_health_statuses && res.service_health_statuses.length) {
								dropdownValues = _.map(res.service_health_statuses, function(item) {
									return { id: String(item.health_status_id), text: item.label };
								});
							}
						}
					},
					schedule: {
						url: '/oncall/schedules/meta',
						onSuccess: function(res) {
							if (res.schedules && res.schedules.length) {
								var schedules = _.map(res.schedules, function(data){
									return [data.id, data.name];
								});
								dropdownValues = self.constructDropdownValues(schedules, eventType);
							}
						}
					}
				}
				
				var url = eventTypeMap[eventType] ? eventTypeMap[eventType].url : '/audit_logs/sub_level?' + params;
				privateApiAjax({
					url: API_V2_PATH + url,
					type: 'GET',
					dataType: 'json',
					success: $.proxy(function(res){
						if(eventTypeMap[eventType]) {
							eventTypeMap[eventType].onSuccess(res);
						} else {
							dropdownValues = res.length > 0 ? this.constructDropdownValues(res, eventType) : [];
						}
						this.setDropdownValues(dropdownData, dropdownValues, eventType);
						this.showNestedDropdown(eventType, dropdownValues, dropdownData);
						const elementSelector = (dropdownData[0].id == '#audit_export_event_type' || dropdownData[0].id == '#audit_export_event_sub_type') ? '#audit_export_form' : '#auditlogs-filters';
						$(elementSelector + ' .level-3 label').text(this.getFilterLevel2LabelValues(eventType));
						$loadingIcon.addClass('hide');
					}, this),
					error: $.proxy(function(err){
						dropdownValues = [];
						this.setDropdownValues(dropdownData, dropdownValues, eventType);
						$loadingIcon.addClass('hide');
					}, this)
				});
			}
		},
		constructDropdownValues: function(responseData, eventType) {
			var dropdownValues =  _.map(responseData, function(data){
				return {id: data[0], text: unescapeHtml(data[1])};
			});
			var sortedValues = _.sortBy(dropdownValues, 'text');
			if(eventType === 'actor') {
				sortedValues = [];
				sortedValues.unshift({id: '--', text: I18n.t('js_translations.audit_logs.performed_by.all_users')});
			}
			else if(eventType === 'actor'){
				sortedValues.unshift({id: '--', text: I18n.t('js_translations.audit_logs.performed_by.all_agents')});
			}
			return sortedValues;
		},
		setDropdownValues: function(dropdownData, dropdownValues,eventType) {
			if(eventType == 'actor'){
				_.each(dropdownData, function(obj){
					$(obj.id).select2({
						data: dropdownValues,
						placeholder: obj.placeholder,
						allowClear: true,
						language: {
							searching: function() {
											return I18n.t('js_translations.audit_logs.performed_by.loading_options');
							}
						},
						escapeMarkup: function(markup) {
							return markup;
						},
						ajax: {
							url: "/search/autocomplete/requesters?all_users=true",
							dataType: 'json',
							quietMillis: 250,
							data: function(term, page) {
								searched_term = term;
											return {
															q: term,
											};
							},
							results: function(data, page, query) {
								var all_results = [];
								data.results.forEach(function (item) {
									//Removing Forgotten users
									if(!item.forgotten){
										all_results.push({id: item.id, text: `<div class='audit-logs-filter-name'>${item.value}</div><div class="mt2 audit-logs-filter-email">${item.email ? item.email : ''}</div>`});
									}
								});
								if(all_results.length === 0 && query.term.length === 0){
									all_results.push({id: '--' , text: I18n.t('js_translations.audit_logs.performed_by.all_users')})
									all_results.push({text: `<div class='hr-lines'><span>${I18n.t('js_translations.freshcaller.or')}</span></h2>`})
									all_results.push({text: I18n.t('js_translations.audit_logs.performed_by.type_to_search')})
								}
								return {results: all_results};
							},
							cache: true
			}
					});
				});
			}
			else if(eventType == 'requester'){
				_.each(dropdownData, function(obj){
					$(obj.id).select2({
						data: dropdownValues,
						placeholder: obj.placeholder,
						allowClear: true,
						minimumInputLength: 2,
						escapeMarkup: function(markup) {
							return markup;
					},
					formatInputTooShort: function (args) {
						return I18n.t('js_translations.audit_logs.performed_by.please_enter_more_characters');
					},
					ajax: {
							url: "/search/autocomplete/requesters?all_users=true",
							dataType: 'json',
							quietMillis: 250,
							data: function(term, page) {
											return {
															q: term,
											};
							},
							results: function(data, page) {
								var all_results = [];
											data.results.forEach(function (item) {
												if(!item.helpdesk_agent && !item.forgotten){
													all_results.push({id: item.id, text: `<div class='audit-logs-filter-name'>${item.value}</div><div class="mt2 audit-logs-filter-email">${item.email ? item.email : ''}</div>`});
												}
											});
								return {results: all_results};
							},
							cache: true
						},
					});
				});
			}
			else{
				var dropdownAttributes;
				_.each(dropdownData, function(obj){
					dropdownAttributes = {
						allowClear: true,
						data: dropdownValues,
						placeholder: obj.placeholder
					};
					if(obj.id == '#audit_date_selector'){
						dropdownAttributes['minimumResultsForSearch'] = -1;
					}
					$(obj.id).select2(dropdownAttributes);
				});
			}
			this.setExportNameValueFromFilter(dropdownData);
		},
		setExportNameValueFromFilter: function(dropdownData) {
			// prefill export name dropdown if filter name dropdown selected
			if(dropdownData[0].id === "#audit_export_event_name") {
				var filterNameValue = $("#audit_export_event_name").data('filterValue');
				if(filterNameValue) {
					setTimeout(function() {
						$("#audit_export_event_name").val(filterNameValue).trigger('change');
					});
				}
			}
		},
		showNestedDropdown: function(eventType, dropdownValues, dropdownData) {
			if(eventType != 'actor') {
				var $nameDropdownId = $(dropdownData[0].id);
				$nameDropdownId.val('').trigger('change');
				$nameDropdownId.parent().toggleClass('hide', !dropdownValues.length > 0);
			}
		},
		resizeTableHeader: function(){
			var firstRowTd, computedWidth, covertedWidth;
			$('table.table-header thead tr' ).find("td").each(function(index) {
				firstRowTd = $('table.table-content tbody:not(.hide) > tr').find("td").eq(index)[0];
				if(firstRowTd) {
					computedWidth = window.getComputedStyle(firstRowTd, null).getPropertyValue('width');
					covertedWidth = parseInt(computedWidth.replace(/[^-\d\.]/g, ''), 10);
					$(this).css("width", covertedWidth + "px");
				}
			});
			$('table.table-header thead').css("width", $('table.table-content tbody:not(.hide)').outerWidth() + "px");
			auditLogs.addToolTip($('.audit_page:not(.hide) .changed-log a'), "below", 7);
			auditLogs.addToolTip($('.audit_page:not(.hide) .agent-link'), "above", -7);
		},
		workspaceImageError: function(img) {
			$(img).parent().hide().closest('.ws-logo-name-wrapper').find('.ws-logo').removeClass('hide');
		},
		showRequesterAuditLogs: function() {
			this.audit_objects.push({id: 'requester', text: window.mspEnabled ? I18n.t("js_translations.audit_logs.transformer.object_type.msp_user") : I18n.t("js_translations.audit_logs.transformer.object_type.user")});
			this.audit_objects.sort((a, b) => a.text.localeCompare(b.text));
		},
		init: function(){
			this.invokeSidePaneAndEvents();
			this.initDropdowns();
			this.invokePlugins();
			this.attachEvents();
				// IF ESM ACCOUNT AND CURRENT WORKSPACE IS GLOBAL OR SINGLE WORKSPACE MODE
				// SHOW REQUESTER AUDIT LOGS
				var is_global_workspace = window.currentWorkspace.id === this.globalWorkspaceId;
				var is_single_workspace = window.singleWorkspaceMode;
				if(is_global_workspace || is_single_workspace){
					this.showRequesterAuditLogs();
				}
		}
	};

	auditLogs.init();
	auditLogs.getAuditLogs(null, false);
});
