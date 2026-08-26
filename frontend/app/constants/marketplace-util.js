import { singularize } from 'ember-inflector';
import { REQ_INFO } from 'freshservice/constants/widgets-sidebar/tickets/details';

// ESign is a global event and not specific to any module, can be included in necessary modules
const eSignEvents = {
	sendForESign: 'eSign.sendForESign',
	viewDocumentStatus: 'eSign.viewDocumentStatus'
}

const MarketplaceConstants = {
	emitableEvents: {
		setValue: 'mkpSetValue',
		interfaceValue: 'mkpInterfaceValue',
		click: 'mkpClick',
		start: 'mkpStartTimer',
		toggle: 'mkpToggleTimer',
		defaultApps: 'mkpDefaultApps',
		setOptions: 'mkpSetOptions',
		setSubmitBtnOptions: 'mkpSetSubmitBtnOptions'
	},

	commonEmitableEventActions: [
		"setValue", "click", "start", "toggle", "defaultApps"
	],

	setSubmitBtnOptionApis: [
		"conversationSendStatus", "ticketCreateOption"
	],

	eventMap: {
		newTicket: {
			subject: 'ticket.subjectChanged',
			requesterId: 'ticket.requesterChanged',
			requester: 'ticket.requesterEmailFilled',
			status: 'ticket.statusChanged',
			urgency: 'ticket.urgencyChanged',
			impact: 'ticket.impactChanged',
			priority: 'ticket.priorityChanged',
			responderId: 'ticket.agentChanged',
			groupId: 'ticket.groupChanged',
			departmentId: 'ticket.departmentChanged',
			category: 'ticket.categoryChanged',
			subCategory: 'ticket.subCategoryChanged',
			itemCategory: 'ticket.itemChanged',
			customFields: 'ticket.customFieldChanged',
			mkpModalClose: 'ticket.mkpModalClosed',
			workspaceId: 'ticket.workspaceChanged'
		},
		ticket: {
			source: 'ticket.sourceChanged',
			status: 'ticket.statusChanged',
			urgency: 'ticket.urgencyChanged',
			type: 'ticket.typeChanged',
			impact: 'ticket.impactChanged',
			priority: 'ticket.priorityChanged',
			responderId: 'ticket.agentChanged',
			groupId: 'ticket.groupChanged',
			departmentId: 'ticket.departmentChanged',
			category: 'ticket.categoryChanged',
			subCategory: 'ticket.subCategoryChanged',
			itemCategory: 'ticket.itemChanged',
			customFields: 'ticket.customFieldChanged',
			conversationSubmit: 'ticket.submitClick',
			showReplyEditor: 'ticket.replyClick',
			showForwardEditor: 'ticket.forwardClick',
			showNoteEditor: 'ticket.notesClick',
			propertiesLoaded: 'ticket.propertiesLoaded',
			propertiesUpdated: "ticket.propertiesUpdated",
			timerStart: 'ticket.startTimer',
			timerStop: 'ticket.stopTimer',
			timerUpdate: 'ticket.updateTimer',
			timerDelete: 'ticket.deleteTimer',
			childTicketAssociated: 'ticket.childticketAssociated',
			closeTicket: 'ticket.closeTicketClick',
			previousTicketClick: 'ticket.previousTicketClick',
			nextTicketClick: 'ticket.nextTicketClick',
			assetAssociated: 'ticket.assetAssociated',
			taskAdded: 'ticket.taskAdded',
			taskUpdated: 'ticket.taskUpdated',
			problemAssociated: 'ticket.problemAssociated',
			changeAssociated: 'ticket.changeAssociated',
			mkpModalClose: 'ticket.mkpModalClosed',
			moveWorkspaceClick: 'ticket.moveWorkspaceClick',
			...eSignEvents
		},
		newSR: {
			mkpModalClose: 'serviceRequest.mkpModalClosed',
			workspaceId: 'serviceRequest.workspaceChanged'
		},
		newChange: {
			priority: 'change.priorityChanged',
			status: 'change.statusChanged',
			responderId: 'change.agentChanged',
			groupId: 'change.groupChanged',
			changeType: 'change.typeChanged',
			impact: 'change.impactChanged',
			risk: 'change.riskChanged',
			departmentId: 'change.departmentChanged',
			category: 'change.categoryChanged',
			subCategory: 'change.subCategoryChanged',
			itemCategory: 'change.itemChanged',
			plannedStartDate: 'change.plannedStartDateChanged',
			plannedEndDate: 'change.plannedEndDateChanged',
			customFields: 'change.customFieldChanged',
			mkpModalClose: 'change.mkpModalClosed',
			workspaceId: 'change.workspaceChanged'
		},
		change: {
			submitNote: 'change.submitNote',
			priority: 'change.priorityChanged',
			status: 'change.statusChanged',
			responderId: 'change.agentChanged',
			groupId: 'change.groupChanged',
			changeType: 'change.typeChanged',
			impact: 'change.impactChanged',
			risk: 'change.riskChanged',
			departmentId: 'change.departmentChanged',
			category: 'change.categoryChanged',
			subCategory: 'change.subCategoryChanged',
			itemCategory: 'change.itemChanged',
			plannedStartDate: 'change.plannedStartDateChanged',
			plannedEndDate: 'change.plannedEndDateChanged',
			customFields: 'change.customFieldChanged',
			mkpModalClose: 'change.mkpModalClosed',
			propertiesUpdated: "change.propertiesUpdated",
			timerStart: 'change.startTimer',
			timerStop: 'change.stopTimer',
			timerUpdate: 'change.updateTimer',
			timerDelete: 'change.deleteTimer'
		}
	},

	OVERLAYS: ['showModal'],

	MAX_TOP_NAV_APPS_COUNT: 1,

	interfaceNameMap: {
		newTicket: {
			methods: ['showConfirm', 'showModal', 'showNotify', 'hideElement', 'showElement', 'enableElement', 'disableElement', 'resize', 'closeInstance', 'setValue', 'hideAddNewRequesterBtns', 'setOptions'],
			fields: ['status', 'priority', 'urgency', 'impact', 'agent', 'department', 'group', 'category', 'subCategory', 'item', 'requester', 'subject', 'addRequester', 'associateAsset', 'ticketCreateOption'],
			setOptionsFields: ['source', 'status', 'priority', 'urgency', 'impact', 'agent', 'department', 'group']
		},
		ticket: {
			methods: ['defaultApps', 'showConfirm', 'showModal', 'showNotify', 'hideElement', 'showElement', 'enableElement', 'disableElement', 'setValue', 'click', 'resize', 'closeInstance', 'start', 'toggle', 'setOptions', 'hideAssociateAssetOption'],
			fields: ['attachments', 'ticketDelete', 'dueDateEdit', 'source', 'urgency', 'impact', 'status', 'priority', 'type', 'agent', 'department', 'note', 'category', 'subCategory', 'item', 'group', 'subject', 'timer', 'conversationSendStatus', 'reply', 'forward', 'addNote', 'editor', 'addTask', 'noteType', 'editTicket', 'ticketClose', 'ticketNoteEdit', 'ticketNoteDelete', 'associateAsset', 'expandTicketDescription', 'task'],
			setOptionsFields: ['source', 'status', 'priority', 'type', 'urgency', 'impact', 'agent', 'department', 'group']
		},
		newSR: {
			methods: ['showConfirm', 'showModal', 'showNotify', 'hideElement', 'showElement', 'enableElement', 'disableElement', 'resize', 'closeInstance', 'setValue'],
			fields: ['requester', 'requestedFor', 'requestForSomeone']
		},
		newChange: {
			methods: ['showConfirm', 'showModal', 'showNotify', 'hideElement', 'showElement', 'enableElement', 'disableElement', 'resize', 'closeInstance', 'setValue'],
			fields: ['status', 'priority', 'impact', 'risk', 'type', 'agent', 'department', 'category', 'subCategory', 'item', 'group', 'plannedStartDate', 'plannedEndDate', 'planningFields']
		},
		change: {
			methods: ['showConfirm', 'showModal', 'showNotify', 'hideElement', 'showElement', 'enableElement', 'disableElement', 'setValue', 'resize', 'closeInstance', 'start', 'toggle'],
			fields: ['planningFields', 'defaultFields', 'status', 'risk', 'priority', 'agent', 'type', 'impact', 'department', 'category', 'subCategory', 'item', 'group', 'plannedStartDate', 'plannedEndDate']
		},
	},

	interfaceActions: {
		hide: { property: 'hidden', value: true },
		show: { property: 'hidden', value: false },
		enable: { property: 'editable', value: true },
		disable: { property: 'editable', value: false },
		setValue: { property: 'value', value: null },
		click: { property: 'click', value: true },
		start: { property: 'start', value: null },
		toggle: { property: 'toggle', value: null },
		defaultApps: { property: 'defaultApp', value: true },
		setOptions: { property: 'setOption', value: null }
	},

	INTERFACE_OPTS: {
		actionElementMap: {
			showNotify: {},
			showConfirm: {},
			showModal: {},
			showDialog: {},
			openCandidateEmailEditor: {},
			closeInstance: {},
			resize: {}
		},
		modalConfig: {
			modal: {
				title: '',
				widthLowerLimit: 30,
				widthHigherLimit: 70,
				characterLimit: { title: 35 }
			},
			dialog: {
				title: '',
				characterLimit: { title: 30 }
			},
			confirmation: {
				message: '',
				saveLabel: 'fs.marketplace.confirmBox.save',
				cancelLabel: 'fs.marketplace.confirmBox.cancel',
				dialogTimeout: 30000,
				characterLimit: {
					saveLabel: 11,
					cancelLabel: 11,
					message: 100
				}
			},
			notification: {
				message: '',
				defaultType: 'success',
				types: ['success', 'info', 'warning', 'error', 'danger'],
				timeout: 10000,
				characterLimit: { message: 100 },
				messageLength: 100,
				titleLength: 30
			}
		},
		resizeConstants: {
			MAX_HEIGHT_PERCENT: 80,
			MAX_HEIGHT: 700,
			PERCENTAGE: 'percentage',
			PIXEL: 'pixel',
			HEIGHT_REGEX: /(\d+)(px|%|vh)*/
		}
	},

	LOCATIONS: {
		new_ticket_sidebar: {
			services: ['DataAPI', 'EventAPI', 'InterfaceAPI'],
			hasViewport: true
		},
		new_ticket_background: {
			services: ['DataAPI', 'EventAPI', 'InterfaceAPI'],
			hasViewport: false
		},
		new_ticket_description_editor: {
			services: ['DataAPI', 'EventAPI', 'InterfaceAPI'],
			hasViewport: true
		},
		ticket_sidebar: {
			services: ['DataAPI', 'EventAPI', 'InterfaceAPI'],
			hasViewport: true
		},
		ticket_background: {
			services: ['DataAPI', 'EventAPI', 'InterfaceAPI'],
			hasViewport: false
		},
		ticket_requester_info: {
			services: ['DataAPI', 'EventAPI', 'InterfaceAPI'],
			hasViewport: true
		},
		ticket_top_navigation: {
			services: ['DataAPI', 'EventAPI', 'InterfaceAPI'],
			hasViewport: false
		},
		ticket_conversation_editor: {
			services: ['DataAPI', 'EventAPI', 'InterfaceAPI'],
			hasViewport: true
		},
		new_service_request_sidebar: {
			services: ['DataAPI', 'EventAPI', 'InterfaceAPI'],
			hasViewport: true
		},
		new_service_request_background: {
			services: ['DataAPI', 'EventAPI', 'InterfaceAPI'],
			hasViewport: false
		},
		new_change_sidebar: {
			services: ['DataAPI', 'EventAPI', 'InterfaceAPI'],
			hasViewport: true
		},
		new_change_background: {
			services: ['DataAPI', 'EventAPI', 'InterfaceAPI'],
			hasViewport: false
		},
		change_sidebar: {
			services: ['DataAPI', 'EventAPI', 'InterfaceAPI'],
			hasViewport: true
		},
		change_background: {
			services: ['DataAPI', 'EventAPI', 'InterfaceAPI'],
			hasViewport: false
		},
		contact_sidebar: {
			services: ['DataAPI', 'EventAPI', 'InterfaceAPI'],
			hasViewport: true
		},
		full_page_app: {
			services: ['DataAPI', 'EventAPI', 'InterfaceAPI'],
			hasViewport: true
		}
	},

	FOREGROUND_LOCATIONS: ['new_ticket_sidebar', 'ticket_sidebar', 'contact_sidebar', 'ticket_requester_info', 'new_service_request_sidebar', 'new_change_sidebar', 'change_sidebar'],
	BACKGROUND_LOCATIONS: ['new_ticket_background', 'ticket_background', 'new_service_request_background', 'new_change_background', 'change_background'],
	PARENT_SIDEBAR_LOCATIONS: ['ticket_requester_info'],
	SIDEBAR_LOCATIONS: ['ticket_sidebar', 'contact_sidebar', 'ticket_requester_info', 'new_ticket_sidebar', 'new_change_sidebar', 'change_sidebar'],
	ICON_ONLY_LOCATIONS: ['new_ticket_description_editor', 'ticket_top_navigation', 'ticket_conversation_editor'],
	PARENT_LOCATION: {
		ticket_requester_info: REQ_INFO
	},
	DEFAULT_APPS: ['Skype'],

	dataApiMap: {
		globalApis: ['loggedInUser', 'domainName', 'hostName'],
		pageApis: {
			ticket: {
				modelApis: ['requester', 'group', 'ticket', 'department', 'requestedFor'],
				backendApis: { // for associatedTasks, associatedChanges and recentChildTickets we are capturing only first page of data due to paginated apis
					associatedTasks: 'tasks?page=1&per_page=30',
					recentChildTickets: 'child-tickets?page=1&per_page=30',
					requesterAssets: 'assets?page=1&filter_type=ticket_filter&source=mkp&requester_id=',
					ticketAssets: 'associated_assets',
					requestedItemsActiveDocuments: 'active_requested_documents',
					associatedChange: 'changes?change_type=change',
					associatedChanges: 'changes?change_type=change',
					associatedProblem: 'problems',
					agent: 'agents/',
					ticketInventory: 'associated-cis?association_type=cis&page=1&per_page=30'
				},
				arrayResponseBackendApis: ['associatedTasks', 'recentChildTickets', 'requesterAssets', 'ticketAssets', 'requestedItemsActiveDocuments', 'ticketInventory']
			},
			change: {
				modelApis: ['requester', 'group', 'change', 'backoutPlan', 'changeImpact', 'changePlan', 'changeReason'],
				backendApis: {
					agent: 'agents/'
				}
			},
			contact: {
				modelApis: ['requester', 'department'],
				backendApis: {}
			}
		},
		dateFields: ['createdAt', 'updatedAt', 'dueBy', 'frDueBy', 'last_active_at', 'lastActiveAt', 'plannedStartDate', 'plannedEndDate', 'closedAt'],
		pageUrlMap: {
			ticket: 'tickets',
			change: 'changes'
		},
		associationNameMap: {
			associatedProblem: 'problems',
			associatedChange: 'changes'
		},
		arrayFields: ['ccEmails','fwdEmails', 'replyCcEmails', 'ticketCcEmails', 'tags', 'agentIds', 'cc_emails', 'fwd_emails', 'reply_cc', 'tkt_cc']
	},

	namingConversion: {
		setValue: {
			group: 'groupId',
			agent: 'responderId',
			requester: 'requesterId',
			department: 'departmentId',
			category: 'category',
			subCategory: 'subCategory',
			item: 'itemCategory',
			to: 'toEmails',
			cc: 'ccEmails',
			bcc: 'bccEmails',
			from: 'fromEmail'
		},
		hide: {
			group: 'group_id',
			agent: 'responder_id',
			requester: 'requester_id',
			department: 'department_id',
			cc: 'ccEmails',
			bcc: 'bccEmails',
			from: 'fromEmail'
		},
		click: {

		},
		setOptions: {
			group: 'group_id',
			agent: 'responder_id',
			department: 'department_id'
		},
		aliases: {
			show: 'hide',
			disable: 'hide',
			enable: 'hide'
		},
		newSR: {
			setValue: {
				requestForSomeone: 'showRequestFor',
				requester: 'email',
				requestFor: 'requestedFor'
			},
			hide: {
				requestForSomeone: 'reqForSomeone',
				requester: 'email'
			}
		},
		overrides: {
			newChange: {
				hide: {
					type: 'change_type',
					plannedStartDate: 'planned_start_date',
					plannedEndDate: 'planned_end_date'
				},
				setValue: {
					type: 'changeType'
				}
			},
			change: {
				hide: {
					type: 'change_type',
					plannedStartDate: 'planned_start_date',
					plannedEndDate: 'planned_end_date'
				},
				setValue: {
					type: 'changeType'
				}
			}
		}
	},

	ALLOWED_MKP_FIELDS: {
		ticket_property: [
			"source", "status", "priority", "urgency", "impact", "type", "responderId", "departmentId", "groupId", "category", "subCategory", "itemCategory"
		],
		reply_form: [
			"fromEmail", "ccEmails", "bccEmails"
		],
		forward_form: [
			"toEmails", "fromEmail", "ccEmails", "bccEmails"
		],
		note_form: [
			"toEmails"
		],
		new_ticket_property: [
			"status", "priority", "urgency", "impact", "responderId", "departmentId", "groupId", "category", "subCategory", "itemCategory", "requesterId", 'subject'
		],
		new_SR_form: [
			"email", "requestedFor", "showRequestFor"
		],
		new_change_property: [
			"status", "priority", "impact", "risk", "changeType", "responderId", "departmentId", "groupId", "category", "subCategory", "itemCategory", "plannedStartDate", "plannedEndDate"
		],
		change_property: [
			"status", "priority", "impact", "risk", "changeType", "responderId", "departmentId", "groupId", "category", "subCategory", "itemCategory", "plannedStartDate", "plannedEndDate"
		]
	},

	CUSTOM_FIELDS_EVENT_NAME: 'customFields',

	MARKETPLACE_EVENT_API: {
		TICKETS_FIELDS_MAP: { groupId: 'group', responderId: 'agent', priority: 'priorityName', status: 'statusName', source: 'sourceName', urgency: 'urgencyName', impact: 'impactName' },
		TICKETS_PROPERTY_MAP: { groupId: 'group_id', departmentId: 'department_id', responderId: 'responder_id', type: 'ticket_type' }
	},

	APP_PLACEHOLDER_CATEGORIES : {
		accountAndWorkspaceLevelAppPlaceholder: [
			'new_service_request_sidebar',
			'new_service_request_background',
			'contact_sidebar',
			'ticket_sidebar',
			'ticket_background',
			'ticket_top_navigation',
			'ticket_conversation_editor',
			'ticket_requester_info',
			'change_sidebar',
			'change_background',
			'new_ticket_sidebar',
			'new_ticket_background',
			'new_ticket_description_editor',
			'new_change_sidebar',
			'new_change_background'
		]
	},
	PLACEHOLDERS_REQUIRING_WORKSPACE_SELECTION: [
		'new_ticket_sidebar',
		'new_ticket_background',
		'new_ticket_description_editor',
		'new_change_sidebar',
		'new_change_background'
	],
	PAGE_TYPE_REQUIRING_WORKSPACE_SELECTION: ["new"]
};

const POD_LIST_NAMES = {
	'podapsoutheast2': 'au',
	'podeucentral1': 'euc',
	'podapsouth1': 'ind',
	'poduseast1': 'us'
}

const isMkpSupported = (moduleName) => ['ticket', 'change'].includes(singularize(moduleName));
export { MarketplaceConstants, POD_LIST_NAMES, isMkpSupported};
