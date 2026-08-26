const PERSONALISATION_URLS = {
	sso: {
		url: '/admin/security',
		page_type: 'legacy'
	},
	data_security: {
		url: 'https://www.freshworks.com/security/',
		page_type: 'external'
	},
	popular_integrations: {
		url: 'admin.marketplace.apps.index',
		page_type: 'ember'
	},
	hippa: {
		url: 'https://support.freshservice.com/en/support/solutions/articles/238705-freshworks-commitment-towards-hipaa-compliance',
		page_type: 'external'
	},
	msp: {
		url: '/itil/portals#portals',
		page_type: 'legacy'
	},
	sandbox: {
		url: '/a/admin/sandbox',
		page_type: 'ws_hardrefresh'
	},
	create_ticket: {
		url: 'tickets.new',
		page_type: 'ember'
	},
	resolve_ticket: {
		url: 'tickets.view.index',
		page_type: 'ember'
	},
	ai_incident_management: {
		url: 'tickets.view.index',
		page_type: 'ember',
		topic: 'onboarding-freddy-ai-summary'
	},
	create_article: {
		url: 'solutions.index.all_articles',
		page_type: 'ember',
		param: 'all_articles'
	},
	automate_ticket_resolution: {
		url: '/admin/automators',
		page_type: 'ws_hardrefresh'
	},
	create_custom_fields: {
		url: '/admin/form_fields/ticket#ticket_fields',
		page_type: 'ws_hardrefresh'
	},
	create_asset: {
		url: '/cmdb/items',
		page_type: 'legacy'
	},
	create_software_asset: {
		url: 'sam.index',
		page_type: 'ember'
	},
	automate_asset_discovery: {
		url: '/itil/scan_agents_ui',
		page_type: 'hardrefresh'
	},
	connect_monitoring_tool: {
		url: '/a/admin/itom/alert-integrations/sources',
		page_type: 'ws_hardrefresh'
	},
	create_schedule: {
		url: '/a/admin/itom/oncall-schedules',
		page_type: 'ws_hardrefresh'
	},
	create_change: {
		url: 'changes.view.index',
		page_type: 'ember'
	},
	setup_cab: {
		url: '/itil/cabs',
		page_type: 'legacy'
	},
	associate_change: {
		url: 'changes.view.index',
		page_type: 'ember',
	},
	create_project: {
		url: 'projects.boot',
		page_type: 'ember',
		param: 'projects'
	},
	update_project: {
		url: 'projects.boot',
		page_type: 'ember',
		param: 'tasks'
	},
	create_workspace: {
		url: '/admin/home',
		page_type: 'legacy'
	},
	setup_email_channel: {
		url: '/ws/3/admin/email_configs',
		page_type: 'legacy',
		topic: 'onboarding-setup-workspace-email'
	},
	raise_sr: {
		url: 'catalog.request-items',
		page_type: 'ember',
		topic: 'onboarding-raise-service-request'
	},
	create_journey: {
		url: 'admin/journey-configs',
		page_type: 'react'
	},
	initiate_journey: {
		url: '/support/journeys',
	},
	create_doc_template: {
		url: '/a/admin/document-templates?video_dialog=true',
		page_type: 'ws_hardrefresh'
	},
	view_ticket_dashboard: {
		url: '/a/dashboard/default',
		page_type: 'ws_hardrefresh'
	},
	create_ticket_report: {
		url: '/analytics',
		page_type: 'legacy'
	}
};

const IMAGES = {
	popularIntegrations: {
		slackIcon: "/a/assets/images/onboarding/slack.svg",
		teamsIcon: "/a/assets/images/onboarding/ms-teams.svg",
		office365Icon: "/a/assets/images/onboarding/ms-office-365.svg",
		bamboohrIcon: "/a/assets/images/onboarding/bamboo-hr.svg",
		workdayIcon: "/a/assets/images/onboarding/workday.svg"
	}
}

const SVG_MAP = {
	ticketing: {
		icon: 'ticket-icon',
		class: 'size-18 mr22'
	},
	helpdesk_management: {
		icon: 'knowledge-cue',
		class: 'size-16 mr24'
	},
	asset_management: {
		icon: 'asset',
		class: 'size-18 mr22'
	},
	it_management: {
		icon: 'alerts',
		class: 'size-16 mr24'
	},
	change_management: {
		icon: 'changes',
		class: 'size-16 mr24'
	},
	project_management: {
		icon: 'project_management',
		class: 'size-18 mr22'
	},
	esm: {
		icon: 'settings',
		class: 'size-18 mr22'
	},
	journey: {
		icon: 'journey',
		class: 'size-18 mr22'
	},
	doc_management: {
		icon: 'doc_management',
		class: 'size-18 mr22'
	}
}

const RENAME_MAP = {
	hr: {
		journey: 'journey_hr',
		doc_management: 'doc_management_hr'
	}
}

const ONBOARDING_EMAIL_CONFIG_SETUP_TOPIC = 'onboarding-email-config-setup';

export { PERSONALISATION_URLS, IMAGES, SVG_MAP, ONBOARDING_EMAIL_CONFIG_SETUP_TOPIC, RENAME_MAP };
