import { assign } from '@ember/polyfills';

const WIDGET_LIBRARY = [
	{
		type: 0,
		title: 'fs.dashboard.widgets.scorecard',
		name: 'scorecard',
		icon: 'score-card',
		moduleType: "1",
		widgetCategory: "es_widget",
		dimension: { width: 1, height: 1, x: 0, y: 0 },
		limitexceeded: false,
		limitexceededContent: 'fs.dashboard.edit.limit_exceed.es_widgets',
		ariaLabel: 'fs.dashboard.edit.aria_label.scorecard',
		configData: {
			filterId: null
		},
		filterParams: {
			type: 'scorecard',
			moduleType: 'moduleType',
			filterId: 'configData.filterId',
			subFilterId: 'configData.subFilterId'
		}
	},
	{
		type: 1,
		icon: 'bar-chart',
		title: 'fs.dashboard.widgets.bar_chart',
		name: "barchart",
		moduleType: 1,
		widgetCategory: "es_widget",
		dimension: { width: 2, height: 3, w: 2, h: 3 },
		limitexceeded: false,
		limitexceededContent: 'fs.dashboard.edit.limit_exceed.es_widgets',
		ariaLabel: 'fs.dashboard.edit.aria_label.barchart',
		active: true,
		configData: {
			filterId: null,
			category: null
		},
		filterParams: {
			type: 'barchart',
			moduleType: 'moduleType',
			filterId: 'configData.filterId',
			category: 'configData.category',
			options: 'configData.options',
			subModuleType: 'configData.subModuleType'
		}
	},
	{
		type: 5,
		icon: 'donut-chart',
		title: 'fs.dashboard.widgets.donut_chart',
		name: "piechart",
		moduleType: 1,
		widgetCategory: "es_widget",
		limitexceededContent: 'fs.dashboard.edit.limit_exceed.es_widgets',
		ariaLabel: 'fs.dashboard.edit.aria_label.piechart',
		dimension: { width: 2, height: 3, w: 2, h: 3 },
		limitexceeded: false,
		active: true,
		configData: {
			filterId: null,
			category: null
		},
		filterParams: {
			type: 'piechart',
			moduleType: 'moduleType',
			filterId: 'configData.filterId',
			category: 'configData.category',
			options: 'configData.options',
			subModuleType: 'configData.subModuleType'
		}
	},
	{
		type: 2,
		icon: 'leaderboard',
		title: 'fs.dashboard.widgets.leaderboard',
		name: "leaderboard",
		moduleType: 0,
		widgetCategory: "leaderboard",
		dimension: { width: 2, height: 2 },
		limitexceeded: false,
		limitexceededContent: 'fs.dashboard.edit.limit_exceed.leaderboard',
		limitexceededWSContent: 'fs.dashboard.edit.limit_exceed.leaderboard_per_workspace',
		ariaLabel: 'fs.dashboard.edit.aria_label.leaderboard',
		active: true,
		configData: {
			filterId: null
		},
		filterParams: {
			type: 'leaderboard'
		}
	},
	{ // this is used only for 'My dashboard', not needed for custom dashboard
		type: 3,
		icon: 'achievements',
		title: 'fs.dashboard.widgets.achievements',
		name: "achievement",
		moduleType: 0,
		widgetCategory:	"achievement",
		refreshInterval: 3600000,
		dimension: { width: 2, height: 3 },
		limitexceded: false,
		limitexceededContent: 'fs.dashboard.edit.limit_exceed.achievements',
		limitexceededWSContent: 'fs.dashboard.edit.limit_exceed.achievements_per_workspace',
		ariaLabel: 'fs.dashboard.edit.aria_label.achievement',
		active: true,
		configData: {
			filterId: null
		},
		filterParams: {
				type: 'achievement'
		}
	},
	{
		type: 4,
		icon: 'agent-availability',
		title: 'fs.dashboard.widgets.agent_availability',
		name: "agent-availability",
		paramName: "agent_availability",
		widgetCategory: "agent_availability",
		dimension: { width: 2, height: 2 },
		limitexceded: false,
		limitexceededContent: 'fs.dashboard.edit.limit_exceed.agent_availability',
		ariaLabel: 'fs.dashboard.edit.aria_label.agent_availability',
		active: true,
		configData: {
			filterId: null,
			group: null
		},
		filterParams: {
			type: 'agent_availability',
			group: 'configData.group'
		}
	},
	{
		type: 7,
		icon: 'ticket-sla-metrics',
		name: "sla",
		title: 'fs.dashboard.widgets.ticket_metrics',
		widgetCategory: "freshvisual",
		dimension: { width: 2, height: 3 },
		moduleType: 0,
		limitexceeded: false,
		limitexceededContent: 'fs.dashboard.edit.limit_exceed.analytics',
		ariaLabel: 'fs.dashboard.edit.aria_label.sla',
		active: true,
		configData: {
			filterId: null,
			group: null
		},
		filterParams: {
			type: 'sla',
			group: 'configData.group',
			duration: 30
		}
	},
	{
		type: 8,
		icon: 'average-resolution-time',
		title: "fs.dashboard.widgets.average_resolution_time",
		name: 'avg_resolution',
		widgetCategory: "freshvisual",
		dimension: { width: 2, height: 3 },
		moduleType: 0,
		limitexceeded: false,
		limitexceededContent: 'fs.dashboard.edit.limit_exceed.analytics',
		ariaLabel: 'fs.dashboard.edit.aria_label.avg_resolution',
		active: true,
		configData: {
			filterId: null,
			group: null
		},
		filterParams: {
			type: 'avg_resolution',
			group: 'configData.group',
			duration: 30
		}
	},
	{
		type: 9,
		icon: 'average-first-response-time',
		name: 'avg_first_response',
		title: "fs.dashboard.widgets.avg_first_response",
		widgetCategory: "freshvisual",
		dimension: { width: 2, height: 3 },
		moduleType: 0,
		limitexceeded: false,
		limitexceededContent: 'fs.dashboard.edit.limit_exceed.analytics',
		ariaLabel: 'fs.dashboard.edit.aria_label.avg_first_response',
		active: true,
		configData: {
			filterId: null,
			group: null
		},
		filterParams: {
			type: 'avg_first_response',
			group: 'configData.group',
			duration: 30
		}
	},
	{
		type: 10,
		icon: 'approval-widget',
		title: "fs.dashboard.widgets.approval_widget",
		name: "approval",
		moduleType: 0,
		widgetCategory: "approval",
		dimension: { width: 1, height: 1 },
		limitexceeded: false,
		limitexceededContent: 'fs.dashboard.edit.limit_exceed.approval_widget',
		ariaLabel: 'fs.dashboard.edit.aria_label.approval_widget',
		active: true,
		configData: {
			filterId: null
		},
		filterParams: {
			type: 'approval'
		}
	}
];

const MODULE_TYPE_DATA = [
	{
		id: "1",
		name: "fs.modules.Tickets",
		untranslatedName: "Tickets"
	},
	{
		id: "5",
		name: "fs.modules.tasks",
		untranslatedName: "Tasks"
	},
	{
		id: "3",
		name: "fs.modules.problems",
		untranslatedName: "Problems"
	},
	{
		id: "2",
		name: "fs.modules.changes",
		untranslatedName: "Changes"
	},
	{
		id: "4",
		name: "fs.modules.releases",
		untranslatedName: "Releases"
	},
	{
		id: "7",
		name: "fs.modules.onboardings",
		untranslatedName: "Onboarding"
	},
	{
		id: "8",
		name: "fs.modules.offboardings",
		untranslatedName: "Offboarding"
	},
	{
		id: "9",
		name: "fs.modules.journeys",
		untranslatedName: "Journeys"
	}
]

const getWidgetType = (type) => {
  let widgetList = WIDGET_LIBRARY;
  return widgetList.find(widget => widget.type === type);
};

const getModuleData = (id) => {
  let moduleType = MODULE_TYPE_DATA;
  return moduleType.find(module => module.id === id.toString());
};

// color class name for created scorecard and color Palette is mentioned in SCORE_CARD_COLOR_CLASS_NAMES
// any change in the background color or border color for the below mentioned classes should be made in dashboard/_main.scss
const SCORE_CARD_COLOR_CLASS_NAMES = [
	{
		name      : 'fs.dashboard.edit.colors.water',
		className : 'lavender'
	},
	{
		name      : 'fs.dashboard.edit.colors.science_blue',
		className : 'deep-sky-navy-blue'
	},
	{
		name      : 'fs.dashboard.edit.colors.white',
		className : 'white'
	},
	{
		name      : 'fs.dashboard.edit.colors.blue_violet',
		className : 'violet-light-slate-blue'
	},
	{
		name      : 'fs.dashboard.edit.colors.iceberg',
		className : 'humming-bird'
	},
	{
		name      : 'fs.dashboard.edit.colors.medium_green',
		className : 'lime-yellow-bahia-green'
	},
	{
		name      : 'fs.dashboard.edit.colors.white_lilac',
		className : 'solitude'
	},
	{
		name      : 'fs.dashboard.edit.colors.waikawa_grey',
		className : 'san-marino-danube-blue'
	},
	{
		name      : 'fs.dashboard.edit.colors.blue_chalk',
		className : 'alice-blue'
	},
	{
		name      : 'fs.dashboard.edit.colors.sand_dune',
		className : 'ferra-sandrift-brown'
	},
];

const THRESHOLD_CLASS_DATA = {
    'alert-card': {
        iconClass: "alert-icon",
		iconName: "alert-orange",
		toolTipText: "fs.dashboard.show.warning"
    },
    'critical-card': {
        iconClass: "critical-icon",
		iconName: "critical-orange",
		toolTipText: "fs.dashboard.show.critical"
    }
};

const WIDGET_CATEGORY = [
	'es_widget',
	'leaderboard',
	'achievement',
	'freshvisual',
	'agent_availability',
	'approval'
];

const WIDGET_REFRESH_INTERVAL = {
	es_widget 		: 60000, // 1 Min
	leaderboard 	: 600000, // 10 Min
	achievement 	: 600000, // 10 Min
	freshvisual 	: 1800000, // 30 Min
	agent_availability : 600000, // 10 Min
	approval: 180000 // 3 Min
}

const PLAN_BASED_WIDGET_REFRESH_INTERVAL = {
	Sprout 			: assign({}, WIDGET_REFRESH_INTERVAL, { es_widget: -1,  leaderboard: -1, achievement: -1, freshvisual: -1, agent_availability: -1, approval: -1}),
	Blossom			: assign({}, WIDGET_REFRESH_INTERVAL, { es_widget: 180000, approval: 600000}),
	Garden 			: assign({}, WIDGET_REFRESH_INTERVAL, { es_widget: 180000, approval: 600000}),
	Estate 			: assign({}, WIDGET_REFRESH_INTERVAL, { es_widget: 60000, approval: 180000}),
	Esm 			: assign({}, WIDGET_REFRESH_INTERVAL, { es_widget: 180000, approval: 600000}),
	Forest 			: assign({}, WIDGET_REFRESH_INTERVAL, { es_widget: 60000, approval: 180000}),
	BlossomFeb2018	: assign({}, WIDGET_REFRESH_INTERVAL, { es_widget: 180000, approval: 600000}),
	GardenFeb2018 	: assign({}, WIDGET_REFRESH_INTERVAL, { es_widget: 180000, approval: 600000}),
	EstateFeb2018 	: assign({}, WIDGET_REFRESH_INTERVAL, { es_widget: 60000, approval: 180000}),
	ForestFeb2018 	: assign({}, WIDGET_REFRESH_INTERVAL, { es_widget: 60000, approval: 180000}),
	Starter 		: assign({}, WIDGET_REFRESH_INTERVAL, { es_widget: 180000, approval: 600000}),
	Growth 			: assign({}, WIDGET_REFRESH_INTERVAL, { es_widget: 180000, approval: 600000}),
	Pro 			: assign({}, WIDGET_REFRESH_INTERVAL, { es_widget: 60000, approval: 180000}),
	Enterprise 		: assign({}, WIDGET_REFRESH_INTERVAL, { es_widget: 60000, approval: 180000}),
	Core 		: assign({}, WIDGET_REFRESH_INTERVAL, { es_widget: 180000, approval: 600000}), // growth value.
	BusinessTeamPro 		: assign({}, WIDGET_REFRESH_INTERVAL, { es_widget: 180000, approval: 600000})
}

const PlanBasedWidgetInterval = (planName) => {
	return PLAN_BASED_WIDGET_REFRESH_INTERVAL[planName];
};

const WIDGET_TYPES = {
	scoreCard : 0,
	barChart: 1,
	leaderBoard: 2,
	agentAvailability: 4,
	donutChart: 5,
	sla: 7,
	avgResolution: 8,
	avgFirstResponse: 9,
	achievements: 3,
	approval: 10
}

const MODULE_TYPES = {
	tickets: '1',
	tasks: '5',
	problems: '3',
	changes: '2',
	releases: '4',
	onboarding: '7',
	offboarding: '8',
	journeys: '9'
}

const DEFAULT_QUERY_MODULE_TYPES = { 
	7: 'onboarding', 
	8: 'offboarding', 
	9: 'journeys' 
};

const JOURNEY_REQUEST_ACTIVITY_TYPE = 'Journeys::JourneyRequestActivity'

const SUB_MODULE_TYPES_MAP = {
	[JOURNEY_REQUEST_ACTIVITY_TYPE]: 'activities'
}

const EXCLUDED_WIDGET_LIBRARY_NAMES_FOR_MSP = ['approval'];

const INCLUDED_MODULE_TYPE_DATA_IDS_FOR_MSP = ['1', '5'];

const agentAvailabilityPrefOptions = (intl) => [{
		availablility_mode: 2,
		title: intl.t('fs.dashboard.edit.agent-availability.controlled_automically'),
		subTitle: intl.t('fs.dashboard.edit.agent-availability.controlled_automically_subtitle')
	}, {
		availablility_mode: 1,
		title: intl.t('fs.dashboard.edit.agent-availability.controlled_manually'),
		subTitle: intl.t('fs.dashboard.edit.agent-availability.controlled_manually_subtitle')
	}
];

const TASK_DEFAULT_FIELD = (intl) => [
	{
		name: intl.t('fs.common.assigned_to'),
		value: 'owner_id'
	}
];

export {
	getWidgetType,
	getModuleData,
	PlanBasedWidgetInterval,
	WIDGET_LIBRARY,
	MODULE_TYPE_DATA,
	SCORE_CARD_COLOR_CLASS_NAMES,
	THRESHOLD_CLASS_DATA,
	WIDGET_CATEGORY,
	WIDGET_TYPES,
	MODULE_TYPES,
	DEFAULT_QUERY_MODULE_TYPES,
	SUB_MODULE_TYPES_MAP,
	JOURNEY_REQUEST_ACTIVITY_TYPE,
	EXCLUDED_WIDGET_LIBRARY_NAMES_FOR_MSP,
	INCLUDED_MODULE_TYPE_DATA_IDS_FOR_MSP,
	agentAvailabilityPrefOptions,
	TASK_DEFAULT_FIELD
};
