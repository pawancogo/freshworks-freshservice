const PLAN_GOALS = [
	{
			name: 'starter',
			pricePerMonth: '$19',
			index: 0,
			goal:[
					{name:"improve_customer_experience", selected:true,  features:[ 'know_management' , 'csat_survey' ] , class : 'default'},
					{name:"it_productivity" , selected:false, features:[ 'workflow_automation', 'canned_responses', 'analytics_basic' ]},
					{name:"optimize_it_operations" ,selected:false, features:[ 'acl_basic', 'default_sla', 'default_business' ]}
			]
	},
	{
			name: 'growth',
			pricePerMonth: '$49',
			index: 1,
			goal:[
					{name:"improve_customer_experience",selected:true,  features:[ 'emp_onboard' , 'service_catalog', 'portal_custom', 'approval_workflows' ] ,class : 'default'},
					{name:"it_productivity" ,selected:false, features:[ 'business_rules', 'priority_matrix', 'agent_detect' ]},
					{name:"manage_asset_lifecycle" ,selected:false, features:[ 'it_inventory', 'automate_asset', 'purchase_order', 'asset_relationship', 'qr_barcode_asset' ]},
					{name:"optimize_it_operations" ,selected:false, features:[ 'multiple_sla', 'msp_mode', 'multiple_business' ]}
			]
	},
	{
			name: 'pro',
			pricePerMonth: '$89',
			index: 2,
			goal:[
					{name:"it_productivity" ,selected:true, features:[ 'team_dashboards', 'analytics_pro' ] , class : 'default'},
					{name:"manage_asset_lifecycle" ,selected:false, features:[ 'contract_manage', 'software_license']},
					{name:"optimize_it_operations" ,selected:false, features:[ 'it_ops_manage', 'acl_pro', 'ip_whitelisting', 'change_manage', 'project_manage', 'problem_manage' ]}
			]
	},
	{
			name: 'enterprise',
			pricePerMonth: '$109',
			index: 3,
			goal:[
					{name:"improve_customer_experience",selected:true,  features:[ 'freddy_virtual' ] , class : 'default'},
					{name:"it_productivity" ,selected:false, features:[ 'ml_powered', 'freddy_solution', 'freddy_ticket', 'freddy_canned' ]},
					{name:"optimize_it_operations" ,selected:false, features:[ 'sand_box', 'audit_logs' ]}
			]
	}
	// Ignoring BusinessTeamPro here (since we're not opening BusinessTeamPro in Explore Plan). @narendran - will check later when we open essentials in explore Plan.
];

const GOAL_FILTER = [
		{
				'name': 'improve_customer_experience',
				'selected': false
		},
		{
				'name': 'it_productivity',
				'selected': false
		},
		{
				'name': 'manage_asset_lifecycle',
				'selected': false
		},
		{
				'name': 'optimize_it_operations',
				'selected': false
		}
];

const PLAN_NAMES_ID = {
		starter: { name: 'Starter', id: 11 },
		growth: { name: 'Growth', id: 12 },
		pro: { name: 'Pro', id: 13 },
		enterprise: { name: 'Enterprise', id: 14 },
		Starter: 'starter',
		Growth: 'growth',
		Pro: 'pro',
		Enterprise: 'enterprise'
};

const PLAN_ID = {
		'11': 'starter',
		'12': 'growth',
		'13': 'pro',
		'14': 'enterprise'
}


const TRIAL_STATUS = {
	'active': 1,
	'expired': 2,
	'cancelled': 3
};

const FEATURE_IMAGES = {
	know_management:"/a/assets/images/thp/compare-plan/know_management.png",
	csat_survey:"/a/assets/images/thp/compare-plan/csat_survey.png",
	emp_onboard:"/a/assets/images/thp/compare-plan/emp_onboard.png",
	portal_custom:"/a/assets/images/thp/compare-plan/portal_custom.png",
	approval_workflows:"/a/assets/images/thp/compare-plan/approval_workflows.png",
	freddy_virtual:"/a/assets/images/thp/compare-plan/freddy_virtual.png",
	service_catalog:"/a/assets/images/thp/compare-plan/service_catalog.png",
	workflow_automation:"/a/assets/images/thp/compare-plan/workflow_automation.png",
	canned_responses:"/a/assets/images/thp/compare-plan/canned_responses.png",
	analytics_basic:"/a/assets/images/thp/compare-plan/analytics_basic.png",
	business_rules:"/a/assets/images/thp/compare-plan/business_rules.png",
	priority_matrix:"/a/assets/images/thp/compare-plan/priority_matrix.png",
	agent_detect:"/a/assets/images/thp/compare-plan/agent_detect.png",
	analytics_pro:"/a/assets/images/thp/compare-plan/analytics_pro.png",
	team_dashboards:"/a/assets/images/thp/compare-plan/team_dashboards.png",
	ml_powered:"/a/assets/images/thp/compare-plan/ml_powered.png",
	freddy_solution:"/a/assets/images/thp/compare-plan/freddy_solution_new.png",
	freddy_ticket:"/a/assets/images/thp/compare-plan/freddy_ticket.png",
	freddy_canned:"/a/assets/images/thp/compare-plan/freddy_canned.png",
	it_inventory:"/a/assets/images/thp/compare-plan/it_inventory.png",
	automate_asset:"/a/assets/images/thp/compare-plan/automate_asset.png",
	purchase_order:"/a/assets/images/thp/compare-plan/purchase_order.png",
	asset_relationship:"/a/assets/images/thp/compare-plan/asset_relationship.png",
	qr_barcode_asset:"/a/assets/images/thp/compare-plan/qr_barcode_asset.png",
	contract_manage:"/a/assets/images/thp/compare-plan/contract_manage.png",
	software_license:"/a/assets/images/thp/compare-plan/software_license.png",
	acl_basic:"/a/assets/images/thp/compare-plan/acl_basic.png",
	default_sla:"/a/assets/images/thp/compare-plan/default_sla.png",
	default_business:"/a/assets/images/thp/compare-plan/default_business.png",
	multiple_sla:"/a/assets/images/thp/compare-plan/multiple_sla.png",
	multiple_business:"/a/assets/images/thp/compare-plan/multiple_business.png",
	msp_mode:"/a/assets/images/thp/compare-plan/msp_mode.png",
	it_ops_manage:"/a/assets/images/thp/compare-plan/it_ops_manage.png",
	acl_pro:"/a/assets/images/thp/compare-plan/acl_pro.png",
	ip_whitelisting:"/a/assets/images/thp/compare-plan/ip_whitelisting.png",
	change_manage:"/a/assets/images/thp/compare-plan/change_manage.png",
	project_manage:"/a/assets/images/thp/compare-plan/project_manage.png",
	problem_manage:"/a/assets/images/thp/compare-plan/problem_manage.png",
	sand_box:"/a/assets/images/thp/compare-plan/sand_box.png",
	audit_logs:"/a/assets/images/thp/compare-plan/audit_logs.png",
	}

export { PLAN_GOALS, GOAL_FILTER, PLAN_ID, PLAN_NAMES_ID, TRIAL_STATUS, FEATURE_IMAGES };
