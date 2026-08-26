const GOALS = [
	'improve_agent_productivity',
	'enhance_end_user_experience',
	'resolve_tickets_faster',
];

const FEATURE_ICON_MAPPING = {
	scenario_automations: 'scenario-automations',
	canned_responses: 'canned-responses',
	employee_onboarding: 'employee-onboarding',
	service_items: 'service-catalog',
	workflows: 'workflows',
	business_rules: 'business-rules',
	virtual_agent: 'virtual-agent',
	ticket_templates: 'form-template',
	orchestration_apps_integrated: 'orchestration-center',
	round_robin: 'round-robin',
	solution_articles: 'knowledge-base',
};

const SINGLE_USECASE_FETAURE = [
	'canned_responses',
	'scenario_automations',
	'ticket_templates',
];

const AGENT_BUCKETS = ['1-10', '11-20', '21-50', '51-100', '>100'];

const SEGMENTS = ['Commercial', 'Enterprise', 'Mid_Market', 'SMB'];

const PERCENTILE_BENCHMARKS = ['25', '50'];

const FEATURE_DETAILS = {
	workflows: {
		percentage: {
			'1-10': {
				Commercial: '35%',
				Enterprise: '3%',
				Mid_Market: '12%',
				SMB: '44%',
			},
			'11-20': {
				Commercial: '15%',
				Enterprise: '62%',
				Mid_Market: '4%',
				SMB: '51%',
			},
			'21-50': {
				Commercial: '51%',
				Enterprise: '52%',
				Mid_Market: '67%',
				SMB: '45%',
			},
			'51-100': {
				Commercial: '34%',
				Enterprise: '59%',
				Mid_Market: '22%',
				SMB: '6%',
			},
			'>100': {
				Commercial: '34%',
				Enterprise: '37%',
				Mid_Market: '27%',
				SMB: '26%',
			},
		},
		tab_banners: [
			'/a/assets/images/recommended-features/workflow-auto-assign-tickets.svg',
			'/a/assets/images/recommended-features/workflow-automate-approvals.svg',
			'/a/assets/images/recommended-features/workflow-prioritize-tickets.svg',
		],
		cta: '/admin/automators',
		no_of_use_case: 3,
	},
	canned_responses: {
		percentage: {
			'1-10': {
				Commercial: '33%',
				Enterprise: '3%',
				Mid_Market: '28%',
				SMB: '15%',
			},
			'11-20': {
				Commercial: '16%',
				Enterprise: '57%',
				Mid_Market: '4%',
				SMB: '15%',
			},
			'21-50': {
				Commercial: '55%',
				Enterprise: '8%',
				Mid_Market: '28%',
				SMB: '4%',
			},
			'51-100': {
				Commercial: '16%',
				Enterprise: '21%',
				Mid_Market: '2%',
				SMB: '6%',
			},
			'>100': {
				Commercial: '19%',
				Enterprise: '16%',
				Mid_Market: '41%',
				SMB: '6%',
			},
		},
		tab_banners: ['/a/assets/images/recommended-features/canned-response.svg'],
		cta: '/helpdesk/canned_responses/folders',
		no_of_use_case: 1,
	},
	service_items: {
		percentage: {
			'1-10': {
				Commercial: '4%',
				Enterprise: '53%',
				Mid_Market: '28%',
				SMB: '15%',
			},
			'11-20': {
				Commercial: '16%',
				Enterprise: '57%',
				Mid_Market: 'nil',
				SMB: 'nil',
			},
			'21-50': {
				Commercial: '4%',
				Enterprise: '74%',
				Mid_Market: '50%',
				SMB: '4%',
			},
			'51-100': {
				Commercial: '31%',
				Enterprise: '4%',
				Mid_Market: '11%',
				SMB: '7%',
			},
			'>100': {
				Commercial: '66%',
				Enterprise: '8%',
				Mid_Market: '34%',
				SMB: 'nil',
			},
		},
		tab_banners: [
			'/a/assets/images/recommended-features/service-catalog-hr.svg',
			'/a/assets/images/recommended-features/service-catalog-it.svg',
			'/a/assets/images/recommended-features/service-catalog-marketing.svg',
			'/a/assets/images/recommended-features/service-catalog-legal-finance.svg',
		],
		cta: '/catalog/items',
		no_of_use_case: 4,
	},
	orchestration_apps_integrated: {
		percentage: {
			'1-10': {
				Commercial: '11%',
				Enterprise: 'nil',
				Mid_Market: 'nil',
				SMB: '6%',
			},
			'11-20': {
				Commercial: '33%',
				Enterprise: 'nil',
				Mid_Market: '22%',
				SMB: '17%',
			},
			'21-50': {
				Commercial: '17%',
				Enterprise: '4%',
				Mid_Market: '24%',
				SMB: '36%',
			},
			'51-100': {
				Commercial: '34%',
				Enterprise: '59%',
				Mid_Market: '37%',
				SMB: '3%',
			},
			'>100': {
				Commercial: '34%',
				Enterprise: '37%',
				Mid_Market: '27%',
				SMB: '28%',
			},
		},
		tab_banners: [
			'/a/assets/images/recommended-features/orchestration-user-provisioning.svg',
			'/a/assets/images/recommended-features/orchestration-automate-sr.svg',
			'/a/assets/images/recommended-features/orchestration-actions.svg',
		],
		cta: '/admin/orchestration_center',
		no_of_use_case: 3,
	},
	round_robin: {
		percentage: {
			'1-10': {
				Commercial: '60%',
				Enterprise: '74%',
				Mid_Market: '58%',
				SMB: '58%',
			},
			'11-20': {
				Commercial: '33%',
				Enterprise: '84%',
				Mid_Market: '51%',
				SMB: '57%',
			},
			'21-50': {
				Commercial: '66%',
				Enterprise: '8%',
				Mid_Market: '67%',
				SMB: '33%',
			},
			'51-100': {
				Commercial: '86%',
				Enterprise: '79%',
				Mid_Market: '27%',
				SMB: '35%',
			},
			'>100': {
				Commercial: '87%',
				Enterprise: '37%',
				Mid_Market: '27%',
				SMB: '61%',
			},
		},
		tab_banners: [],
		cta: '/groups#agent-group-list',
	},
	ticket_templates: {
		percentage: {
			'1-10': {
				Commercial: '11%',
				Enterprise: 'nil',
				Mid_Market: 'nil',
				SMB: 'nil',
			},
			'11-20': {
				Commercial: '33%',
				Enterprise: 'nil',
				Mid_Market: '22%',
				SMB: '17%',
			},
			'21-50': {
				Commercial: '17%',
				Enterprise: '4%',
				Mid_Market: '24%',
				SMB: '36%',
			},
			'51-100': {
				Commercial: '34%',
				Enterprise: '59%',
				Mid_Market: '37%',
				SMB: '3%',
			},
			'>100': {
				Commercial: '34%',
				Enterprise: '37%',
				Mid_Market: '27%',
				SMB: '28%',
			},
		},
		tab_banners: ['/a/assets/images/recommended-features/ticket-templates.svg'],
		cta: '/admin/form_templates',
		no_of_use_case: 1,
	},
	scenario_automations: {
		percentage: {
			'1-10': {
				Commercial: '7%',
				Enterprise: '7%',
				Mid_Market: '10%',
				SMB: '15%',
			},
			'11-20': {
				Commercial: '52%',
				Enterprise: '4%',
				Mid_Market: '17%',
				SMB: '14%',
			},
			'21-50': {
				Commercial: '12%',
				Enterprise: '47%',
				Mid_Market: '7%',
				SMB: '26%',
			},
			'51-100': {
				Commercial: '25%',
				Enterprise: '59%',
				Mid_Market: '11%',
				SMB: '6%',
			},
			'>100': {
				Commercial: '34%',
				Enterprise: '37%',
				Mid_Market: '27%',
				SMB: '28%',
			},
		},
		tab_banners: [
			'/a/assets/images/recommended-features/scenario-automation.svg',
		],
		cta: '/helpdesk/scenario_automations',
		no_of_use_case: 1,
	},
	solution_articles: {
		percentage: {
			'1-10': {
				Commercial: '8%',
				Enterprise: '7%',
				Mid_Market: '29%',
				SMB: '14%',
			},
			'11-20': {
				Commercial: 'nil',
				Enterprise: '17%',
				Mid_Market: 'nil',
				SMB: '20%',
			},
			'21-50': {
				Commercial: '7%',
				Enterprise: '4%',
				Mid_Market: '14%',
				SMB: '11%',
			},
			'51-100': {
				Commercial: '10%/-55%',
				Enterprise: '33%',
				Mid_Market: '28%',
				SMB: '20%',
			},
			'>100': {
				Commercial: '34%',
				Enterprise: '37%',
				Mid_Market: 'nil',
				SMB: '28%',
			},
		},
		tab_banners: [
			'/a/assets/images/recommended-features/solution-articles-categorize-solutions.svg',
			'/a/assets/images/recommended-features/solution-articles-manage-approvals.svg',
			'/a/assets/images/recommended-features/solution-articles-support-multiple-languages.svg',
		],
		cta: '/a/solutions/articles/filters/all_articles',
		no_of_use_case: 3,
	},
	employee_onboarding: {
		percentage: {
			'1-10': {
				Commercial: '11%',
				Enterprise: 'nil',
				Mid_Market: '4%',
				SMB: '6%',
			},
			'11-20': {
				Commercial: '33%',
				Enterprise: 'nil',
				Mid_Market: '22%',
				SMB: '17%',
			},
			'21-50': {
				Commercial: '17%',
				Enterprise: '5%',
				Mid_Market: '24%',
				SMB: '36%',
			},
			'51-100': {
				Commercial: '34%',
				Enterprise: '59%',
				Mid_Market: '37%',
				SMB: '3%',
			},
			'>100': {
				Commercial: '34%',
				Enterprise: '37%',
				Mid_Market: '27%',
				SMB: '28%',
			},
		},
		tab_banners: [
			'/a/assets/images/recommended-features/eob-build-kits.svg',
			'/a/assets/images/recommended-features/eob-create-checklist.svg',
			'/a/assets/images/recommended-features/eob-add-stakeholders.svg',
		],
		cta: '/admin/employee_onboarding',
		no_of_use_case: 3,
	},
	virtual_agent: {
		percentage: {
			'1-10': {
				Commercial: '21%',
				Enterprise: '21%',
				Mid_Market: '28%',
				SMB: '20%',
			},
			'11-20': {
				Commercial: '25%',
				Enterprise: '83%',
				Mid_Market: '11%',
				SMB: '21%',
			},
			'21-50': {
				Commercial: '14%',
				Enterprise: '10%',
				Mid_Market: '12%',
				SMB: '10%',
			},
			'51-100': {
				Commercial: '13%',
				Enterprise: '33%',
				Mid_Market: '12%',
				SMB: '51%',
			},
			'>100': {
				Commercial: '68%',
				Enterprise: '13%',
				Mid_Market: '13%',
				SMB: '29%',
			},
		},
		tab_banners: [
			'/a/assets/images/recommended-features/virtual-agent-request-services.svg',
			'/a/assets/images/recommended-features/virtual-agent-pose-queries.svg',
		],
		cta: '/admin/virtual_agent/setup',
		no_of_use_case: 2,
	},
	business_rules: {
		percentage: {
			'1-10': {
				Commercial: '21%',
				Enterprise: '21%',
				Mid_Market: '28%',
				SMB: '20%',
			},
			'11-20': {
				Commercial: '25%',
				Enterprise: '83%',
				Mid_Market: '11%',
				SMB: '21%',
			},
			'21-50': {
				Commercial: '14%',
				Enterprise: '10%',
				Mid_Market: '12%',
				SMB: '10%',
			},
			'51-100': {
				Commercial: '13%',
				Enterprise: '33%',
				Mid_Market: '12%',
				SMB: '51%',
			},
			'>100': {
				Commercial: '68%',
				Enterprise: '13%',
				Mid_Market: '13%',
				SMB: '29%',
			},
		},
		tab_banners: [
			'/a/assets/images/recommended-features/business-rules-field-conditions.svg',
			'/a/assets/images/recommended-features/business-rules-mandate-fields.svg',
			'/a/assets/images/recommended-features/business-rules-ticket-closure.svg',
		],
		cta: '/admin/business_rules',
		no_of_use_case: 2,
	},
};

const RECOMMENDED_FEATURES_URL = 'explore-plan/feature-recommendations/recommended-features?goal=%@';

export {
	GOALS,
	FEATURE_ICON_MAPPING,
	SINGLE_USECASE_FETAURE,
	AGENT_BUCKETS,
	SEGMENTS,
	FEATURE_DETAILS,
	RECOMMENDED_FEATURES_URL,
	PERCENTILE_BENCHMARKS
};
