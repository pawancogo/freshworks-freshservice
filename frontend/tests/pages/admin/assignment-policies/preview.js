import {
	create,
	clickable,
	text,
	isVisible,
	collection,
	attribute,
} from 'ember-cli-page-object';

export default create({
	modal: {
		scope: '.preview-policy-modal',
		isVisible: isVisible(),
		title: text('.title-large'),
		close: clickable('[data-test-id="modal-go-it"]'),
	},

	loadingShimmer: {
		scope: '.preview-entity-card-shimmer',
		isVisible: isVisible(),
	},

	hint: text('.title-small'),

	entityCards: collection('.preview-entity-card', {
		click: clickable(),
		subject: text('.subject'),
		status: text('.ticket-status'),
		isSelectable: isVisible('.cursor-pointer'),
		agentName: text('[data-test-id="preview-entity-card-agent-name"]'),
		groupName: text('[data-test-id="preview-entity-card-group-name"]'),
		ticketLink: {
			scope: '[data-test-id="preview-entity-details-link"]',
			href: attribute('href')
		}
	}),

	skillBadge: {
		scope: '[data-test-id="skill-title-badge"]',
		isVisible: isVisible(),
	},

	entityCardInPreview: {
		scope: '.rule-execute-for-entity',
		isVisible: isVisible()
	},

	ruleExecutor: {
		scope: '.preview-configured-rules',
		isVisible: isVisible(),

		backButton: clickable('[data-test-back-button]'),
		confirmButton: clickable('[data-test-confirm-button]'),

		loadingState: isVisible('[data-test-loading]'),

		rules: collection('.preview-execution-result'),

		workScheduleRule: {
			scope: '[data-test-id="work-schedule-agents-rule"]',
			isVisible: isVisible(),
			headerTitleText: text('.execution-result-header-title p'),
			count: text('[data-test-available-count]'),
		},

		workspaceAgentsRule: {
			scope: '[data-test-id="workspace-agents-rule"]',
			isVisible: isVisible(),
			headerTitleText: text('.execution-result-header-title p'),
		},

		skillRule: {
			scope: '[data-test-id="skill-rule"]',
			isVisible: isVisible(),
			headerTitleText: text('.execution-result-header-title p'),
			viewDetails: clickable('[data-test-id="execution-result-view-details"]'),
		},

		loadRule: {
			scope: '[data-test-id="load-rule"]',
			isVisible: isVisible(),
			headerTitleText: text('.execution-result-header-title p'),
			viewDetails: clickable('[data-test-id="execution-result-view-details"]'),
			availableAgents: collection('.agent-row-item'),
		},

		executionResult: {
			scope: '[data-test-execution-result]',
			isVisible: isVisible(),
			message: text('.execution-message'),
			hasError: isVisible('.execution-error'),
		},
	},
	selectedAgent: {
		scope: '[data-test-id="selected-agent"]',
		isVisible: isVisible(),
		name: text('[data-test-id="selected-agent-name"]'),
		email: text('[data-test-id="selected-agent-email"]'),
		load: {
			scope: '[data-test-id="selected-agent-load"]',
			isVisible: isVisible(),
			bandwidthInPercent: text('[data-test-id="selected-agent-load-bandwidth-percent"]')
		},
		skill: {
			scope: '[data-test-id="selected-agent-skill"]',
			isVisible: isVisible(),
			proficiency: text('[data-test-id="selected-agent-skill-proficiency"]')
		},
		workSchedule: {
			scope: '[data-test-id="selected-agent-work-schedule"]',
			isVisible: isVisible(),
			name: text('[data-test-id="selected-agent-work-schedule-name"]')
		},
		emptyState: {
			scope: '[data-test-id="selected-agent-empty-state"]',
			isVisible: isVisible(),
			message: text('[data-test-id="selected-agent-empty-state-msg"]')
		}
	},
	emptyStates: {
		scope: '.empty-states',
		isVisible: isVisible(),
		message: text('.empty-state-messages .empty-message'),
	}
});
