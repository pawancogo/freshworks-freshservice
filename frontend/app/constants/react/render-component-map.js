const REACT_COMPONENTS_MAP = {
	time_entries_widget: {
		moduleName: 'timeTracking',
		selectorId: 'react-time-entries-widget',
		componentName: 'TimeEntriesWidget',
	},
	checklist_widget: {
		moduleName: 'sharedLib',
		selectorId: 'checklist-widget',
		componentName: 'ChecklistWidget',
	},
	alert: {
		alertPayloadMapping: {
			moduleName: 'alert',
			selectorId: 'react-alert-payload-mapping',
			componentName: 'PayloadMapping',
		},
	},
	statusPage: {
		templates_selector_panel: {
			moduleName: 'statusPage',
			selectorId: 'template-picker-panel',
			componentName: 'TemplatePickerPanel',
		},
	},
	configureDropdownChoices: {
		moduleName: 'documentTemplates',
		selectorId: 'configure-dropdown-choices',
		componentName: 'ConfigureDropdownChoices',
	},
	postIncidentReport: {
		shareSlider: {
			moduleName: 'postIncidentReport',
			selectorId: 'pir-share-slider',
			componentName: 'ShareSlider',
		},
	},
	viewSharepointSyncDetails: {
		moduleName: 'sharepointSyncLogs',
		selectorId: 'view-sync-details-container',
		componentName: 'SharepointSyncDetailsModal',
	},
	journeys: {
		journey_requests_filter: {
			moduleName: 'journeys',
			selectorId: 'journey-requests-filter',
			componentName: 'JourneyRequestFilterWrapper',
		},
		journey_activities: {
			moduleName: 'journeys',
			selectorId: 'journey-activities',
			componentName: 'JourneyActivities',
		},
	},
	copilotLicenseAssignment: {
		moduleName: 'appWideModals',
		selectorId: 'copilot-license-slider',
		componentName: 'CopilotRecommendModalHost',
	},
	requesterProfileTimeline: {
		moduleName: 'userManagement',
		selectorId: 'requester-profile-timeline',
		componentName: 'RequesterProfileTimeline',
  },
	copilotSTSConsentEnablePopup: {
		moduleName: 'appWideModals',
		selectorId: 'copilot-confirmation-popup',
		componentName: 'AdminSTSEnableInfoPopup'
	},
	copilotDisablePopup: {
		moduleName: 'appWideModals',
		selectorId: 'copilot-disable-popup',
		componentName: 'AdminSTSDisableWarningPopup'
	},
	changes: {
		risk_tab: {
			moduleName: 'changes',
			selectorId: 'change-details-risk-tab',
			componentName: 'ChangeRiskTabContent',
		},
		risk_assessment_widget: {
			moduleName: 'changes',
			selectorId: 'change-details-risk-assessment',
			componentName: 'ChangeRiskAssessmentWidget',
		},
	},
	richTextEditorTinyMce: {
		moduleName: 'richTextEditorTinyMce',
		selectorId: 'rich-text-editor-tiny-mce',
		componentName: 'TinyMceEditor'
	},
	experienceScoreCardWidget: {
		moduleName: 'xlaPolicies',
		selectorId: 'experience-score-card-widget',
		componentName: 'ExperienceScoreCard',
	},
	tickets: {
		copilotSidebar: {
			moduleName: 'copilot',
			selectorId: 'ticket-details-copilot-sidebar',
			componentName: 'STSCopilotSidebar',
		},
	},
  ticketDetails: {
		speedUpResolutionCard: {
			moduleName: 'copilot',
			selectorId: 'ticket-details-speed-up-resolution-card',
			componentName: 'SpeedUpResolutionCard',
		},
		openCopilotSidebarCard: {
			moduleName: 'copilot',
			selectorId: 'ticket-details-open-copilot-sidebar-card',
			componentName: 'OpenSliderInsightCard',
		},
	},
};

const LIFECYCLE_EVENTS = {
	init: 'init',
	componentMounted: 'componentMounted',
	componentUnmounted: 'componentUnmounted',
	componentFullyLoaded: 'componentFullyLoaded',
};

export { REACT_COMPONENTS_MAP, LIFECYCLE_EVENTS };
