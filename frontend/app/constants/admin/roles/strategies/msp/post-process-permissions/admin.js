import { deepCloneNestedObjectWithFunctions } from "freshservice/utils/common";

const CLIENT_PERMISSIONS = {
	dom_type: 'check_box',
	id: 'view_workspace',
	class: 'nested',
	has_hidden: true,
	children: [
		{
			dom_type: 'hidden',
			id: 'view_contacts'
		},
		{
			dom_type: 'hidden',
			id: 'view_department'
		},
		{
			dom_type: 'hidden',
			id: 'view_locations'
		},
		{
			dom_type: 'check_box',
			id: 'manage_workspace'
		},
		{
			dom_type: 'check_box',
			id: 'manage_contacts'
		},
		{
			dom_type: 'check_box',
			id: 'export_contacts'
		},
		{
			dom_type: 'check_box',
			id: 'delete_contact'
		},
		{
			dom_type: 'check_box',
			id: 'manage_locations'
		},
		{
			dom_type: 'check_box',
			id: 'manage_department'
		},
		{
			dom_type: 'check_box',
			id: 'delete_department'
		}
	]
};

const CLIENT_ANALYTICS_PERMISSIONS = [
	{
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
	}
];

const postProcessAdminConditionalPermissions = (modulePermission, account) => {
	const CLIENT_PERMISSIONS_CLONE = deepCloneNestedObjectWithFunctions(CLIENT_PERMISSIONS);
	const CLIENT_ANALYTICS_PERMISSIONS_CLONE = deepCloneNestedObjectWithFunctions(CLIENT_ANALYTICS_PERMISSIONS);
	const operationalAdmin = modulePermission.children.find(entry => entry.id == 'operational_admin');
	const mspExcludedPrivileges = [
		'view_contacts',
		'view_department',
		'manage_workspace',
		'manage_locations',
		'analytics_view_departments',
		'analytics_view_groups',
		'analytics_view_users',
		'manage_scenario_automation_rules',
		'manage_pir_templates',
		'manage_change_templates',
		'analytics_view_copilot',
		'analytics_view_kbase',
		'manage_credentials'
	];
	// TODO: CLEANUP - remove the following if block after feature is GA
	if (!account.hasTempFeature("msp_canned_resp_ui_v2")) {
		mspExcludedPrivileges.push('manage_canned_responses');
	}
	operationalAdmin.children = [CLIENT_PERMISSIONS_CLONE, ...operationalAdmin.children].filter(role => {
		return !mspExcludedPrivileges.includes(role.id);
	});
	if (account.hasFeature("view_roles_page")) {
		operationalAdmin.children = operationalAdmin.children.concat(CLIENT_ANALYTICS_PERMISSIONS_CLONE);
	}
}

export {
	postProcessAdminConditionalPermissions
};
