import { deepCloneNestedObjectWithFunctions } from "freshservice/utils/common";

const ANALYTICS_PERMISSIONS = [{
		dom_type: "check_box",
		id: "analytics_view_users",
		class: "nested",
		children: [{
			dom_type: "check_box",
			id: "analytics_edit_users",
			class: "nested",
			children: [{
				dom_type: "check_box",
				id: "analytics_manage_users"
			}]
		}]
	},
	{
		dom_type: "check_box",
		id: "analytics_view_groups",
		class: "nested",
		children: [{
			dom_type: "check_box",
			id: "analytics_edit_groups",
			class: "nested",
			children: [{
				dom_type: "check_box",
				id: "analytics_manage_groups"
			}]
		}]
	},
	{
		dom_type: "check_box",
		id: "analytics_view_departments",
		class: "nested",
		children: [{
			dom_type: "check_box",
			id: "analytics_edit_departments",
			class: "nested",
			children: [{
				dom_type: "check_box",
				id: "analytics_manage_departments"
			}]
		}]
	},
	{
		dom_type: 'check_box',
		id: 'analytics_view_orchestration',
		feature: 'workflow_orchestration',
		class: 'nested',
		children: [{
			dom_type: 'check_box',
			id: 'analytics_edit_orchestration',
			class: 'nested',
			children: [{
				dom_type: 'check_box',
				id: 'analytics_manage_orchestration'
			}]
		}]
	},
	// TODO remove exclude_for_feature check after we support virtual agent for MSP enabled accounts
	{
		dom_type: 'check_box',
		id: 'analytics_view_virtual_agent',
		feature: 'virtual_agent',
		exclude_for_feature: 'msp_plugin',
		class: 'nested',
		children: [{
			dom_type: 'check_box',
			id: 'analytics_edit_virtual_agent',
			class: 'nested',
			children: [{
				dom_type: 'check_box',
				id: 'analytics_manage_virtual_agent'
			}]
		}]
	},
	{
		dom_type: 'check_box',
		id: 'analytics_view_oncall',
		feature: 'oncall_scheduling',
		class: 'nested',
		children: [{
			dom_type: 'check_box',
			id: 'analytics_edit_oncall',
			class: 'nested',
			children: [{
				dom_type: 'check_box',
				id: 'analytics_manage_oncall'
			}]
		}]
	},
	{
		dom_type: 'check_box',
		id: 'analytics_view_time_off',
		temp_feature: 'itsm_agent_availability',
		class: 'nested',
		children: [{
			dom_type: 'check_box',
			id: 'analytics_edit_time_off',
			class: 'nested',
			children: [{
				dom_type: 'check_box',
				id: 'analytics_manage_time_off'
			}]
		}]
	}
];

const ADMIN = {
	id: "admin",
	children: [
		{
			dom_type: "radio_button",
			id: "operational_admin",
			privilege: "view_admin",
			class: "nested",
			children: [
				//  manage ws
				{
					dom_type: 'check_box',
					id: 'manage_workspace',
					validate: ({ currentAccount }) => { // additional validation beyond temp_feature, and feature checks
						if (!currentAccount.hasMoreThanOneWorkspace || currentAccount.hasFeature('msp_plugin')) {
							return false;
						}
						return true;
					},
				},

				// view agent and agent groups
				{
					dom_type: 'check_box',
					id: 'view_agents',
					children: [
						{
							dom_type: 'check_box',
							id: 'manage_agents',
              class: "nested",
              children: [
                {
                  dom_type: "check_box",
                  temp_feature: "itsm_agent_availability",
                  id: "request_for_absence_for_someone_else"
                },
                {
                  dom_type: "check_box",
                  feature: "route_iq",
                  id: "manage_agent_load"
                },
                {
                  dom_type: "check_box",
                  temp_feature: "itsm_irp_agent_skills",
                  id: "manage_agent_skills"
                },
                {
                  dom_type: "check_box",
                  temp_feature: "itsm_agent_availability",
                  id: "manage_agent_workschedule"
                }
              ]
						},
						{
							dom_type: 'check_box',
							id: 'delete_agent',
						},
						{
							dom_type: 'check_box',
							id: 'export_agents'
						},
						{
							dom_type: 'check_box',
							id: 'assume_agent_identity',
						},
					]
				},

				// view roles
				{
					dom_type: 'check_box',
					id: 'view_roles',
					children:[{
						dom_type: 'check_box',
						id: 'manage_roles',
						validate: ({ model }) => {
							if (model.default && model.name == 'Workspace Admin') {
								return false;
							}
							return true;
						}
					}]
				},

				{
					dom_type: "check_box",
					id: "view_schedules",
					class: "nested",
					feature: "oncall_scheduling",
					children: [{
						dom_type: "check_box",
						id: "override_shifts",
						class: "nested",
						children: [{
							dom_type: "check_box",
							id: "manage_schedules"
						}]
					}]
				},
				{
					dom_type: "check_box",
					id: "manage_canned_responses"
				},
				{
					dom_type: "check_box",
					id: "manage_dispatch_rules"
				},
				{
					dom_type: "check_box",
					id: "manage_supervisor_rules"
				},
				{
					dom_type: "check_box",
					id: "manage_scenario_automation_rules"
				},
				{
					dom_type: "check_box",
					id: "manage_email_settings"
				},
				{
					dom_type: "check_box",
					id: "manage_ticket_templates",
					feature: "form_templates"
				},
				{
					dom_type: "check_box",
					id: "manage_change_templates",
					feature: "form_templates",
					exclude_for_cloud_types: ["ESM"]
				},
				{
					dom_type: "check_box",
					id: "view_journeys",
					feature: "journeys",
					children: [{
						dom_type: "check_box",
						id: "edit_journeys",
						children: [{
							dom_type: "check_box",
							id: "create_journeys",
						}, {
							dom_type: "check_box",
							id: "delete_journeys",
						}]
					}],
				},
				// Assignment Policies
        {
          dom_type: "check_box",
          id: "view_assignment_policies",
          class: "nested",
          feature: "route_iq",
          children: [
            {
              dom_type: "check_box",
              id: "create_assignment_policies",
            },
            {
              dom_type: "check_box",
              id: "edit_assignment_policies",
            },
            {
              dom_type: "check_box",
              id: "delete_assignment_policies"
            }
          ]
        },
				{
					dom_type: "check_box",
					id: "manage_pir_templates",
					feature: "major_incident"
				},
				{
					dom_type: "check_box",
					id: "manage_configuration_settings",
					validate: ({ currentAccount }) => currentAccount.isAssetManagementEnabled
				},
				{
					dom_type: "check_box",
					id: "manage_locations",
					has_hidden: true,
					class: "nested",
					children: [
						{
							dom_type: 'hidden',
							id: 'view_locations'
						}
					]
				},
				{
					dom_type: "check_box",
					id: "view_contacts",
					class: "nested",
					children: [{
							dom_type: 'check_box',
							id: 'export_contacts'
						},{
							dom_type: "check_box",
							id: "manage_contacts"
						},
						{
							dom_type: "check_box",
							id: "assume_contact_identity"
						},
						{
							dom_type: "check_box",
							id: "delete_contact"
						}
					]
				},
				{
					dom_type: "check_box",
					id: "view_department",
					class: "nested",
					children: [{
							dom_type: "check_box",
							id: "manage_department"
						},
						{
							dom_type: "check_box",
							id: "delete_department"
						}
					]
				},
				{
					dom_type: "check_box",
					id: "edit_service_catalog",
					class: "nested",
					feature: "service_catalog",
					has_hidden: true,
					children: [{
							dom_type: 'check_box',
							id: 'delete_service_catalog'
						},
						{
							dom_type: 'check_box',
							id: 'delete_service_item_fields'
						},
						{
							dom_type: 'check_box',
							id: 'create_shared_fields'
						},
						{
							dom_type: 'check_box',
							id: 'edit_shared_fields'
						},
						{
							dom_type: 'check_box',
							id: 'delete_shared_fields'
						}
					]
				},
				{
					dom_type: "check_box",
					id: "manage_change_lifecycle",
					feature: "itil_modules",
					class: "nested",
					has_hidden: true,
					children: [{
							dom_type: 'hidden',
							id:  'manage_status_page_maintenances',
							feature: 'status_page',
						}
					],
				},
				{
					dom_type: "check_box",
					id: "manage_closure_rules"
				},
				{
					dom_type: "check_box",
					id: "schedule_tickets",
					feature: "scheduler"
				},
				{
					dom_type: "check_box",
					id: "manage_agent_availability"
				},
				{
					dom_type: "check_box",
					privilege: "manage_all_projects",
					id: "fr_manage_all_projects",
					feature: "fr_project"
				},
				{
					dom_type: "check_box",
					id: "manage_fields_and_tags"
				},
				{
					dom_type: "check_box",
					id: "manage_business_calendars_and_sla_policies"
				},
				{
					dom_type: "check_box",
					id: "configure_gamification",
					feature: "gamification"
				},
				{
					dom_type: "check_box",
					id: "manage_sandbox",
					feature: "sandbox"
				},
				{
					dom_type: "check_box",
					id: "manage_credentials"
				},
				{
					dom_type: "check_box",
					id: "manage_audit_logs",
					feature: "audit_log"
				},
				{
					dom_type: "check_box",
					id: "configure_alert_management",
					feature: "alert_management"
				},
				{
					dom_type: "check_box",
					id: "configure_financial_management",
					feature: "finance"
				},
				{
					dom_type: "check_box",
					id: "manage_status_page_configs",
					feature: 'status_page'
				},
				{
					dom_type: "check_box",
					id: "manage_solutions",
					info_message: true
				},
				{
					dom_type: "check_box",
					id: "view_change_risk_policies",
					class: "nested",
					temp_feature: "itsm_change_risk_mgmt",
					children: [
						{ dom_type: "check_box", id: "create_change_risk_policies", info_message: true },
						{ dom_type: "check_box", id: "edit_change_risk_policies", info_message: true },
						{ dom_type: "check_box", id: "delete_change_risk_policies" }
					]
				},
				{
					dom_type: "check_box",
					id: "view_change_risk_profiles",
					class: "nested",
					temp_feature: "itsm_change_risk_mgmt",
					children: [
						{ dom_type: "check_box", id: "create_change_risk_profiles" },
						{ dom_type: "check_box", id: "edit_change_risk_profiles" },
						{ dom_type: "check_box", id: "delete_change_risk_profiles", info_message: true }
					]
				},
				{
					dom_type: "check_box",
					id: "view_change_risk_level",
					class: "nested",
					temp_feature: "itsm_change_risk_mgmt",
					children: [
						{ dom_type: "check_box", id: "edit_change_risk_level" }
					]
				},
				{
					dom_type: "check_box",
					id: "view_change_risk_survey",
					class: "nested",
					temp_feature: "itsm_change_risk_survey",
					children: [
						{ dom_type: "check_box", id: "create_change_risk_survey" },
						{ dom_type: "check_box", id: "edit_change_risk_survey" },
						{ dom_type: "check_box", id: "delete_change_risk_survey", info_message: true }
					]
				}
			]

		},
		{
			dom_type: "radio_button",
			id: "admin_tasks",
			class: "nested",
			children: [{
					dom_type: "check_box",
					id: "manage_account"
				}
			]

		}
	],
	conditionalPermissions: (permission, account, getIndexOfPermission) => {
		// DEEP CLONING OBJECT TO PREVENT CONSTANT VARIABLE MUTATION
		let ANALYTICS_PERMISSIONS_CLONE = deepCloneNestedObjectWithFunctions(ANALYTICS_PERMISSIONS);
		// department - label handling
		if (account.hasFeature('msp_plugin') && !account.hasMoreThanOneWorkspace) {
			const viewRequesterIndex = getIndexOfPermission(permission.children[0].children, 'view_contacts');
			const viewRequester = permission.children[0].children[viewRequesterIndex]
			viewRequester['label'] = `${permission.children[0].children[viewRequesterIndex].id}_msp`;
			viewRequester.children.forEach((item)=>{
				item['label'] = `${item.id}_msp`
			})
			const viewDepartmentIndex = getIndexOfPermission(permission.children[0].children, 'view_department');
			const viewDepartment = permission.children[0].children[viewDepartmentIndex]
			viewDepartment['label'] = `${permission.children[0].children[viewDepartmentIndex].id}_msp`;
			viewDepartment.children.forEach((item)=>{
				item['label'] = `${item.id}_msp`
			})
			const analyticsViewDepartmentsIndex = getIndexOfPermission(ANALYTICS_PERMISSIONS_CLONE, 'analytics_view_departments');
			ANALYTICS_PERMISSIONS_CLONE[analyticsViewDepartmentsIndex]['label'] = `${ANALYTICS_PERMISSIONS_CLONE[analyticsViewDepartmentsIndex].id}_msp`;
			ANALYTICS_PERMISSIONS_CLONE[analyticsViewDepartmentsIndex].children[0]['label'] = `${ANALYTICS_PERMISSIONS_CLONE[analyticsViewDepartmentsIndex].children[0].id}_msp`;
			ANALYTICS_PERMISSIONS_CLONE[analyticsViewDepartmentsIndex].children[0].children[0]['label'] = `${ANALYTICS_PERMISSIONS_CLONE[analyticsViewDepartmentsIndex].children[0].children[0].id}_msp`;
		}

		// manage_dispatch_rules - handling
		if (account.hasFeature('workflow')) {
			const manageDispatchRulesIndex = getIndexOfPermission(permission.children[0].children, 'manage_dispatch_rules');
			let workflowLabel = 'manage_workflow_rules_without_alerts';
			if (account.hasFeature('priority_matrix')) workflowLabel = 'manage_workflow_rules_and_priority_matrix_without_alerts';
			permission.children[0].children[manageDispatchRulesIndex]['label'] = workflowLabel;
		}

		// manage_business_calendars_and_sla_policies - handling
		const manageBusinessCalendarsAndSlaAndOlaPoliciesIndex = getIndexOfPermission(permission.children[0].children, 'manage_business_calendars_and_sla_policies');
		permission.children[0].children[manageBusinessCalendarsAndSlaAndOlaPoliciesIndex]['label'] = 'manage_business_calendars_and_sla_and_ola_policies';


		if (account.hasFeature("view_roles_page")) {
			permission.children[0].children = [ ...permission.children[0].children, ...ANALYTICS_PERMISSIONS_CLONE ];
		}
		// Kbase Reporting
			permission.children[0].children.push({
				dom_type: "check_box",
				id: "analytics_view_kbase",
				class: "nested",
				children: [{
					dom_type: "check_box",
					id: "analytics_edit_kbase",
					class: "nested",
					children: [{
						dom_type: "check_box",
						id: "analytics_manage_kbase"
					}]
				}]
        });
		// freddy ai agent reporting
	  if (account.hasFeature('virtual_agent')) {
			permission.children[0].children.push({
				dom_type : 'check_box',
				id       : 'analytics_view_freddy_ai_agent',
				class    : 'nested',
				children : [{
					dom_type : 'check_box',
					id       : 'analytics_edit_freddy_ai_agent',
					class    : 'nested',
					children : [{
						dom_type : 'check_box',
						id       : 'analytics_manage_freddy_ai_agent'
					}]
				}]
			})
		}

		// csat
		if (account.hasTempFeature('csat_survey_serv')) {
			permission.children[0].children.push({
				dom_type: "check_box",
				id: "view_surveys",
				class: "nested",
				children: [
					{
						dom_type: "check_box",
						id: "create_surveys"
					},
					{
						dom_type: "check_box",
						id: "edit_surveys"
					},
					{
						dom_type: "check_box",
						id: "delete_surveys"
					},
					{
						dom_type: "check_box",
						id: "view_triggers",
						class: "nested",
						children: [
							{
								dom_type: "check_box",
								id: "create_triggers"
							},
							{
								dom_type: "check_box",
								id: "edit_triggers"
							},
							{
								dom_type: "check_box",
								id: "delete_triggers"
							}
						]
					}
				]
			});
		} else {
			permission.children[0].children.push({
				dom_type: "check_box",
				has_hidden: true,
				id: "manage_customer_satisfaction_surveys",
				children: [
					{
						dom_type: 'hidden',
						id: 'edit_surveys'
					},
					{
						dom_type: "hidden",
						id: "create_surveys"
					},
					{
						dom_type: "hidden",
						id: "view_surveys"
					},
					{
						dom_type: "hidden",
						id: "delete_surveys"
					},
					{
						dom_type: "hidden",
						id: "view_triggers"
					},
					{
						dom_type: "hidden",
						id: "create_triggers"
					},
					{
						dom_type: "hidden",
						id: "edit_triggers"
					},
					{
						dom_type: "hidden",
						id: "delete_triggers"
					}
				]
			});
		}

		const index = permission.children[0].children.findIndex(element => element.id === 'manage_dispatch_rules');
		permission.children[0].children.splice(index + 1, 0, {
			dom_type: "check_box",
			id: "manage_alert_workflows"
		});

		permission.children[0].children.push({
			dom_type: "check_box",
			id: "analytics_view_copilot",
			class: "nested",
			children: [{
				dom_type: "check_box",
				id: "analytics_edit_copilot",
				class: "nested",
				children: [{
					dom_type: "check_box",
					id: "analytics_manage_copilot"
				}]
			}]
		})

		if (account.hasFeature('status_page')) {
			const manageChangeLifecyclePermissionIndex = getIndexOfPermission(permission.children[0].children, 'manage_change_lifecycle');
			permission.children[0].children[manageChangeLifecyclePermissionIndex].label = 'manage_change_lifecycle_and_scheduled_maintenance'
				permission.children[0].children[manageChangeLifecyclePermissionIndex].children = [
					{
						dom_type: 'hidden',
						id: 'upsert_status_page_maintenances',
						feature: 'status_page',
					},
					{
						dom_type: 'hidden',
						id: 'delete_status_page_maintenances',
						feature: 'status_page',
					}
				];
		}
		// freddy_insights
		if (account.skipFreddyAddonCheck && account.hasFreddyInsightsConfigEnabled) {
			permission.children[0].children.push({
				dom_type: "check_box",
				id: "freddy_insights"
			});
		}

		// Team Dashboard
		if (account.hasFeature('team_dashboard')) {
			permission.children[0].children.splice(1, 0, {
				dom_type: 'check_box',
				id: 'manage_team_dashboards',
				feature: 'team_dashboard'
			});
		}

		if (!account.hasOrIsOldSandboxAccount) {
			const index = permission.children[0].children.findIndex(element => element.id === 'manage_fields_and_tags');
			permission.children[0].children.splice(index + 1, 0, {
				dom_type: 'check_box',
				id: 'manage_restricted_field_group_placeholders'
			});
		}

		if(account.hasFeature('software_asset_management')
			&& account.hasTempFeature('itam_powered_from_device42')
			&& account.hasTempFeature('itom_shm_default_status')) {
			const index = permission.children[0].children.findIndex(element => element.id === 'configure_alert_management');
			permission.children[0].children.splice(index + 1, 0, {
				dom_type: 'check_box',
				id: 'configure_service_health'
			});
		}
		// checklist permissions
		if (account.checklistEnabled) {
			permission.children[0].children.push({
				dom_type: "check_box",
				id: "view_checklist_template",
				class: "nested",
				children: [
					{
						dom_type: "check_box",
						id: "create_checklist_template"
					},
					{
						dom_type: "check_box",
						id: "edit_checklist_template"
					},
					{
						dom_type: "check_box",
						id: "delete_checklist_template"
					},
					{
						dom_type: "check_box",
						id: "manage_checklist_template_mappings",
						info_message: true
					}
				]
			});
		}

		}
};

export {
	ADMIN
}
