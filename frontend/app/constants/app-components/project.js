import { capitalize } from '@ember/string';

const URLS = {
	fetchProjects: 'freshrelease/settings/fetch_projects',
	fetchProject: 'freshrelease/settings/fetch_project',
	fetchLinkedProjects: 'freshrelease/settings/fetch_linked_fr_projects',
	fetchLinkedTasks: 'freshrelease/settings/linked_issues',
	linkProject: 'freshrelease/settings/link_fr_project',
	unlinkProject: 'freshrelease/settings/unlink_fr_project',
	unlinkTask: 'freshrelease/settings/unlink_issue',
	createTask: 'freshrelease/settings/create_issue',
	createProject: 'freshrelease/settings/create_fr_project',
	suggestReporter: 'freshrelease/settings/suggest_reporters',
	suggestAssignees: 'freshrelease/settings/suggest_assignees',
	suggestIssues: 'freshrelease/settings/suggest_issues',
	fetchTaskPriorities: 'freshrelease/settings/fetch_issue_priorities',
	fetchTaskType: 'freshrelease/settings/fetch_issue_types',
	templateList: 'freshrelease/settings/list_project_templates',
	projectUrl: `/ws/{projectID}`,
	projectTaskUrl: `/ws/{projectID}/tasks/{taskID}`,
	slackCollaborationUrl: 'freshrelease/settings/slack-channels'
}

const PARENT_TYPE = {
	INC: 'Incident',
	ALERT: 'Alert',
	PROBLEM: 'problem',
	CHANGE: 'change',
	TICKET: 'ticket'
}

const MODEL_NAME = {
	TICKET: 'Helpdesk::Ticket'
}

const getResourceType = (model, moduleName) => {
	// type attribute is defined on the ticket model
	if (model?.type === PARENT_TYPE.ALERT) {
		return PARENT_TYPE.INC;
	} else {
		if ([PARENT_TYPE.PROBLEM, PARENT_TYPE.CHANGE].includes(moduleName)) {
			return capitalize(moduleName);
		} else if (PARENT_TYPE.TICKET === moduleName) {
			return MODEL_NAME.TICKET;
		}
	}

	// if none of the case match send type by default
	return model?.type;
}

const getProjectKey = (itemKey) => {
	if (itemKey) {
		return /(.+)-/.exec(itemKey)[1];
	}
}

const PAGE_SIZE = 30;

const PROJECT_CATEGORY = { SOFTWARE: 0, BUSINESS: 1 } ;

const PREBUILT_TEMPLATES = {
	softwareDevelopment: [
		{
			id: 'new_app_development',
			name: 'fs.project_management.prebuilt_templates.software_development.new_app_development.title',
			parent: 'softwareDevelopment',
			project_category: PROJECT_CATEGORY.SOFTWARE,
			icon: 'new_app_development',
			description: 'fs.project_management.prebuilt_templates.software_development.new_app_development.description'
		},
		{
			id: 'roadmap_planning',
			name: 'fs.project_management.prebuilt_templates.software_development.roadmap_planning.title',
			parent: 'softwareDevelopment',
			project_category: PROJECT_CATEGORY.BUSINESS,
			icon: 'roadmap_planning',
			description: 'fs.project_management.prebuilt_templates.software_development.roadmap_planning.description'
		}
	],
	itOperations: [
		{
			id: 'new_software_rollout',
			name: 'fs.project_management.prebuilt_templates.it_and_opertaions.new_software_rollout.title',
			parent: 'itOperations',
			project_category: PROJECT_CATEGORY.BUSINESS,
			icon: 'new_software_rollout',
			description: 'fs.project_management.prebuilt_templates.it_and_opertaions.new_software_rollout.description'
		},
		{
			id: 'os_upgrade',
			name: 'fs.project_management.prebuilt_templates.it_and_opertaions.os_upgrade.title',
			parent: 'itOperations',
			project_category: PROJECT_CATEGORY.BUSINESS,
			icon: 'os_upgrade',
			description: 'fs.project_management.prebuilt_templates.it_and_opertaions.os_upgrade.description',
			hasImagePublicSvg: true,
			imagePath: '/a/assets/images/projects/os_upgrade.svg'
		},
		{
			id: 'security_audit',
			name: 'fs.project_management.prebuilt_templates.it_and_opertaions.security_audit.title',
			parent: 'itOperations',
			project_category: PROJECT_CATEGORY.BUSINESS,
			icon: 'security_audit',
			description: 'fs.project_management.prebuilt_templates.it_and_opertaions.security_audit.description'
		}
	],
	hr: [
		{
			id: 'employee_onboarding',
			name: 'fs.project_management.prebuilt_templates.it_and_opertaions.employee_onboarding.title',
			parent: 'hr',
			project_category: PROJECT_CATEGORY.BUSINESS,
			icon: 'employee_onboarding',
			description: 'fs.project_management.prebuilt_templates.it_and_opertaions.employee_onboarding.description',
			hasImagePublicSvg: true,
			imagePath: '/a/assets/images/projects/employee_onboarding.svg'
		},
		{
			id: 'talent_acquisition_plan',
			name: 'fs.project_management.prebuilt_templates.hr.talent_acquisition_plan.title',
			parent: 'hr',
			project_category: PROJECT_CATEGORY.BUSINESS,
			icon: 'talent_acquisition_plan',
			description: 'fs.project_management.prebuilt_templates.hr.talent_acquisition_plan.description'
		},
		{
			id: 'performance_review',
			name: 'fs.project_management.prebuilt_templates.hr.performance_review.title',
			parent: 'hr',
			project_category: PROJECT_CATEGORY.BUSINESS,
			icon: 'performance_review',
			description: 'fs.project_management.prebuilt_templates.hr.performance_review.description'
		}
	],
	finance: [
		{
			id: 'growth_projection_planning',
			name: 'fs.project_management.prebuilt_templates.finance.growth_projection_planning.title',
			parent: 'finance',
			icon: 'growth_projection_planning',
			description: 'fs.project_management.prebuilt_templates.finance.growth_projection_planning.description',
			project_category: PROJECT_CATEGORY.BUSINESS,
			hasImagePublicSvg: true,
			imagePath: '/a/assets/images/projects/growth_projection_planning.svg'
		},
		{
			id: 'budget_planning',
			name: 'fs.project_management.prebuilt_templates.finance.budget_planning.title',
			parent: 'finance',
			icon: 'budget_planning',
			description: 'fs.project_management.prebuilt_templates.finance.budget_planning.description',
			project_category: PROJECT_CATEGORY.BUSINESS,
			hasImagePublicSvg: true,
			imagePath: '/a/assets/images/projects/budget_planning.svg'
		},
		{
			id: 'internal_audit',
			name: 'fs.project_management.prebuilt_templates.finance.internal_audit.title',
			parent: 'finance',
			icon: 'internal_audit',
			description: 'fs.project_management.prebuilt_templates.finance.internal_audit.description',
			project_category: PROJECT_CATEGORY.BUSINESS,
			hasImagePublicSvg: true,
			imagePath: '/a/assets/images/projects/internal_audit.svg'
		}
	],
	legal: [
		{
			id: 'registering_a_partnership',
			name: 'fs.project_management.prebuilt_templates.legal.registering_a_partnership.title',
			parent: 'legal',
			icon: 'registering_a_partnership',
			description: 'fs.project_management.prebuilt_templates.legal.registering_a_partnership.description',
			project_category: PROJECT_CATEGORY.BUSINESS,
			hasImagePublicSvg: true,
			imagePath: '/a/assets/images/projects/registering_a_partnership.svg'
		},
		{
			id: 'vendor_contract_creation',
			name: 'fs.project_management.prebuilt_templates.legal.vendor_contract_creation.title',
			parent: 'legal',
			icon: 'vendor_contract_creation',
			description: 'fs.project_management.prebuilt_templates.legal.vendor_contract_creation.description',
			project_category: PROJECT_CATEGORY.BUSINESS,
			hasImagePublicSvg: true,
			imagePath: '/a/assets/images/projects/vendor_contract_creation.svg'
		},
		{
			id: 'filing_a_patent',
			name: 'fs.project_management.prebuilt_templates.legal.filing_a_patent.title',
			parent: 'legal',
			icon: 'filing_a_patent',
			description: 'fs.project_management.prebuilt_templates.legal.filing_a_patent.description',
			project_category: PROJECT_CATEGORY.BUSINESS,
			hasImagePublicSvg: true,
			imagePath: '/a/assets/images/projects/filing_a_patent.svg'
		}
	]
}

const PREBUILT_TEMPLATE_HEADING = {
	itOperations: {'id': 'itOperations', 'name': 'fs.project_management.prebuilt_templates.it_and_opertaions.title' },
	// softwareDevelopment: {'id': 'softwareDevelopment', 'name': 'fs.project_management.prebuilt_templates.software_development.title'}, will be added once software devlopemnt is fixed
	hr: {'id': 'hr', 'name': 'fs.project_management.prebuilt_templates.hr.title'},
	finance: {'id': 'finance', 'name': 'fs.project_management.prebuilt_templates.finance.title'},
	legal: {'id': 'legal', 'name': 'fs.project_management.prebuilt_templates.legal.title'}
}

const WORKSPACE_TEMPLATE_ORDER = {
	it: ['itOperations', 'hr', 'finance', 'legal'],
	hr: ['hr', 'finance', 'legal'],
	finance: ['finance', 'hr', 'legal'],
	facilities: ['hr', 'finance', 'legal'],
	legal: ['legal', 'hr', 'finance'],
	all_purpose: ['hr', 'finance', 'legal'],
	default: ['itOperations', 'hr', 'finance', 'legal']
}

const PREVIEW_IMAGE_URL = {
	new_app_development: '/a/assets/images/projects/new_app_development.png',
	roadmap_planning: '/a/assets/images/projects/roadmap_planning.png',
	new_software_rollout: '/a/assets/images/projects/new_software_rollout.png',
	os_upgrade: '/a/assets/images/projects/os_upgrade.png',
	security_audit: '/a/assets/images/projects/security_audit.png',
	employee_onboarding: '/a/assets/images/projects/employee_onboarding.png',
	talent_acquisition_plan: '/a/assets/images/projects/talent_acquisition_plan.png',
	hr_team_tasks: '/a/assets/images/projects/hr_team_tasks.png',
	performance_review: '/a/assets/images/projects/performance_review.png',
	growth_projection_planning: '/a/assets/images/projects/growth_projection_planning.png',
	budget_planning: '/a/assets/images/projects/budget_planning.png',
	internal_audit: '/a/assets/images/projects/internal_audit.png',
	registering_a_partnership: '/a/assets/images/projects/registering_a_partnership.png',
	vendor_contract_creation: '/a/assets/images/projects/vendor_contract_creation.png',
	filing_a_patent: '/a/assets/images/projects/filing_a_patent.png'
}

export {
	URLS,
	getResourceType,
	getProjectKey,
	PREBUILT_TEMPLATES,
	PREBUILT_TEMPLATE_HEADING,
	WORKSPACE_TEMPLATE_ORDER,
	PAGE_SIZE,
	PROJECT_CATEGORY,
	PREVIEW_IMAGE_URL
}
