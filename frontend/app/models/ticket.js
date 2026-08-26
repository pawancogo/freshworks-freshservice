import { attr, belongsTo, hasMany } from '@ember-data/model';
import { A } from '@ember/array';
// eslint-disable-next-line ember/no-computed-properties-in-native-classes
import { get, computed } from '@ember/object';
import { memberAction, collectionAction } from 'ember-api-actions';
import { inject as service } from '@ember/service';

import macro from 'macro-decorators';

import { PARENT_TICKET, CHILD_TICKET, INCIDENT, MAJOR_INCIDENT } from 'freshservice/constants/tickets/details';
import { TICKET_STATUS_KEY_BY_VALUE, SR_TYPES, FIREHYDRANT_SOURCE_ID } from 'freshservice/constants/ticket';
import { APPROVAL_KEY_BY_ID, APPROVAL_ID_BY_KEY } from 'freshservice/constants/common/approvals';
import { REQUESTER_FIELD_TRANSFORM_CONFIG } from 'freshservice/constants/fields';

import TrackRelationshipBase from './base/track-relationship-base';

const DEFAULT_STATUSES = TICKET_STATUS_KEY_BY_VALUE;
const RESOLVED_STATUSES = [DEFAULT_STATUSES.RESOLVED, DEFAULT_STATUSES.CLOSED];

const fieldsFetched = 'moduleFields.moduleFieldsLoadTracker.ticketFieldsLoaded';

function getField(name) {
	return macro({
		get() {
			if (get(this, fieldsFetched)) {
				if (name === 'source') {
					return this.moduleFields.ticketSourceFieldValuesMap.get(this[`${name}`]);
				} else {
					let field = this.moduleFields?.ticketFormFields?.findBy('name', name);
					return field && A(field.choices).findBy('id', this[`${name}`])?.value;
				}
			}
		},
	});
}

function getApprovalStatusName() {
	return macro({
		get() {
			if (this.type === INCIDENT) {
				return null;
			}
			return APPROVAL_KEY_BY_ID[parseInt(this.approvalStatus || APPROVAL_ID_BY_KEY['not_requested'])];
		},
	});
}

function isUnderApprovalOrApproved() {
	return macro({
		get() {
			let approvalStatus = this.approvalStatus;
			if(approvalStatus != null) {
				return (approvalStatus == APPROVAL_ID_BY_KEY['requested']) || (approvalStatus == APPROVAL_ID_BY_KEY['approved']);
			}
			return false;
		}
	})
}
export default class TicketModel extends TrackRelationshipBase {
	@service intl;
	@service moduleFields;
	@service shareableEntity;

	@attr('string') subject;
	@attr('string') description;
	@attr('string') descriptionText;
	@attr('string') category;
	@attr('string') subCategory;
	@attr('string') itemCategory;
	@attr('string') humanDisplayId;
	@attr('string') type;
	@attr('string') departmentName;
	@attr('string') state;
	@attr('string') slaStatus;
	@attr('string') approvalStatus;
	@attr('string') resolutionTimeTaken;
	@attr('string') plannedEffort;
	@attr('string') freddy_message_id;
	@attr('string') summary; // attr for freddy summary of the ticket
	// importId, assocAssetId, assocChangeCauseId, assocChangeId, assocProblemId, responderName, requesterStatusName, publicUrl, toEmail added for marketplace data API
	@attr('number', { readOnly: true }) importId;
	@attr('number', { readOnly: true }) assocAssetId;
	@attr('number', { readOnly: true }) assocChangeCauseId;
	@attr('number', { readOnly: true }) assocChangeId;
	@attr([], { readOnly: true }) assocChangeCausesIds;
	@attr([], { readOnly: true }) assocChangesIds;
	@attr('number', { readOnly: true }) assocProblemId;
	@attr('string', { readOnly: true }) responderName;
	@attr('string', { readOnly: true }) requesterStatusName;
	@attr('string', { readOnly: true }) publicUrl;
	@attr('string', { readOnly: true }) toEmail;
	@attr({}, { readOnly: true }) associatedCisAndServicesIds;
	@attr('number') groupId;
	@attr('number') departmentId;
	@attr('number') postIncidentReportId;
	@attr('auto-complete', REQUESTER_FIELD_TRANSFORM_CONFIG) requesterId;
	@attr('auto-complete', REQUESTER_FIELD_TRANSFORM_CONFIG) requestedForId;
	@attr('number') responderId; // Agent id
	@attr('number') emailConfigId; // Tickets/conversation created from email
	@attr('number') displayId;
	@attr('boolean') agent;
	@attr('number') slaPolicyId;
	@attr('number') xlaPolicyId;
	@attr('boolean') isLoanerServiceRequest;
	// setNullOnEmpty without this flag the clear api response will deserialize into model as 'undefined' causing tracking issues
	@attr('iso-date', { setNullOnEmpty: true }) plannedStartDate;
	@attr('iso-date', { setNullOnEmpty: true }) plannedEndDate;
	@attr('boolean') syncWlm;
	@attr('boolean', { defaultValue: false, readOnly: true }) forceAuthenticated;
	@attr('number', { readOnly: true }) alertNotificationStatus;

	@attr('date') acknowledgedAt;
	@attr('number') acknowledgedById;
	@attr('string') createdBy;
	@attr('boolean') emailFailure;
	@attr('boolean') hasRequestedItems;
	@attr('boolean') emailNotificationFailure;

	// default statuses : 2 - open, 3 - pending, 4 - resolved, 5 - closed
	@attr('number') status;
	// For rendering deleted status in summary
	@attr({}, { readOnly: true }) summaryStatus;
	@attr({}, { readOnly: true }) summaryMeta; // Freddy ticket summary meta
	@attr('raw', { readOnly: true }) xla;

	@attr('raw', { defaultValue: () => A([]) }) sharedAttachmentIds;

	// D42 CI IDs - used for template data and form submission when D42 is enabled
	@attr('raw', { defaultValue: () => A([]) }) deviceIds;
	@attr('raw', { defaultValue: () => A([]) }) assetIds;
	@attr('raw', { defaultValue: () => A([]) }) resourceIds;
	@attr('raw', { defaultValue: () => A([]) }) businessappIds;

	/*
		Used for scopedPrivileges changes on property form,
		checked ember-resource-metadata package, on how resource level meta are set,
		due to time constraints, setting meta to ticket model itself, this is a hacky way, will revisit soon
	*/
	@attr({}, { readOnly: true }) meta;

	/*
		Used to check if the ticket is oncall or not,
		based on the value responder side widget will be shown with ack details.
		For an oncall ticket, acknowledged_by_id will have either null or actual value in the api response.
		If the ticket has no oncall group, acknowledged_by_id will not come in the api response.
	*/
	@attr({}, { readOnly: true }) isOncall;

	@computed(fieldsFetched, 'status')
	@getField('status') statusName;

	@attr('number') priority;

	@computed(fieldsFetched, 'priority')
	@getField('priority') priorityName;

	// the computed statusName & priorityName requires the ticket field API to be resolved
	// In certain API the response gives the exact text, like "In progress", which can be directly consumed without fields
	@attr('string') priorityNameText;
	@attr('string') statusNameText;
	@attr('string') associationType;

	@attr('number') urgency;

	@computed(fieldsFetched, 'urgency')
	@getField('urgency')
	urgencyName;

	@attr('number') impact;

	@attr('number') workspaceId;
	@belongsTo('workspace', { async: false }) workspace;

	@computed(fieldsFetched, 'impact')
	@getField('impact')
	impactName;

	@attr('number') source;
	@attr('string', { readOnly: true }) sourcePortalName; // Portal name when ticket created via portal (multi-portal)

	@computed(fieldsFetched, 'source')
	@getField('source')
	sourceName;

	@computed('approvalStatus')
	@getApprovalStatusName()
	approvalStatusName;

	@computed('approvalStatus')
	@isUnderApprovalOrApproved()
	isUnderApprovalOrApproved;

	@attr('boolean', { readOnly: true }) spam;
	@attr('boolean', { defaultValue: false, readOnly: true }) deleted;
	@attr('boolean', { defaultValue: false, readOnly: true }) archived;
	@attr('boolean') frEscalated; // Escalation policy
	@attr('boolean') isEscalated;
	@attr('boolean') isEditable;
	// only permissions which cannot be computed in local, API will send it
	@attr({}) permissions;

	@attr('date', { readOnly: true }) createdAt;
	@attr('date', { readOnly: true }) updatedAt;
	@attr('iso-date') dueBy;
	@attr('date', { readOnly: true }) frDueBy; // First response due time
	@attr('date', { readOnly: true }) closedAt;
	@attr("string", {readOnly: true}) fromEmail; // Required to hide/show reply option

	@attr("string", {readOnly: true}) fromEmail; // Required to hide/show reply option

	@attr() fwdEmails;
	@attr() replyCcEmails;
	@attr('auto-complete', { multiple: true, optionValuePath: 'details', valueFormat: 'string', skipId: true }) ccEmails; //will hold cc emails of reply as well(replied via api)
	@attr() ticketCcEmails; //holds cc emails during ticket creation
	@attr() droppedCcEmails;
	@attr() toEmails;
	@attr() timerActiveAgents; // will hold all active running timeentry agent ids
	@attr() stats;
	@attr('number') hierarchy;
	@attr() phoneCallData;
	@attr() employeeOnboardingData;
	@attr() employeeOffboardingData;
	@attr() surveyResults;
	@attr() csatResponseCount;
	@attr() source;
	@attr() assets;
	@attr() createdByDetails;
	@attr("number") fdTicketId;
	@attr("number") statusPageRefId;
	@attr() resolutionNotes;
	@attr() skill;
	@attr('number') skillId;
  @attr('number', { defaultValue: 0 }) tasksDependencyType;

	@attr('string', { readOnly: true }) totalTimeSpent;
	@attr('boolean', { readOnly: true }) timerRunning;

	@attr('boolean', { readOnly: true }) isShared;
	@attr('boolean', { readOnly: true }) autoStartTimer;

	@attr('string') ticketLang;
	@attr('string') ticketLangChange;
	@attr('string') summaryLang;
	@attr('string') resolutionLang;
	@attr('boolean') routeIqAgentSuggestionNotApplied; // Indicates if the agent has applied the IRP suggestion

	// The toggle that turns on auto translation. Set to true to enable, false to disable.
	@attr('raw') ticketUserPreferences;

	@attr('boolean', { readOnly: true, defaultValue: false }) isAlertsAttached;

	@attr('raw', {
		defaultValue() {
			return {}
		}
	}) customFields;

	@attr('raw', {
		defaultValue() {
			return {}
		}
	}) savedCustomFields;

	@attr('raw', {
		defaultValue() {
			return A([])
		},
		for: 'idNamePair'
	}) tags;

	@belongsTo('agent', { async: false }) responder;
	@belongsTo('requester', { async: false }) requester;
	@belongsTo('requester', { async: false }) requestedFor;
	@belongsTo('department', { async: false }) department;
	@belongsTo('group', { async: false }) group;
	@belongsTo('problem', { async: false }) problem;
	@belongsTo('change', { async: false }) change;
	@belongsTo('status-incident', { inverse: 'ticket'}) statusPageRef;
	@belongsTo('post-incident-report') postIncidentReport;

	@hasMany('conversation', { async: false }) conversations;
	@hasMany('task', {async: false}) tasks;
	@hasMany('time-entry', {async: false}) timeEntries;
	@hasMany('associated-asset', { async: false }) associatedAssets;

	@hasMany('cloudFile', { async: false, inverse: null }) cloudFiles;
	@attr('raw', { defaultValue: () => A([]) }) cloudAttachments;
	@hasMany('attachment', { async: false, inverse: null }) attachments;
	@hasMany('requested-item', { async: false }) requestedItems;

	async fetchAssociatedCisByType(type) {
		const PAGE_SIZE = 100;
		let page = 1;
		let results = [];
		let totalPages = 1;
		const id = this.id;
		if (!id) return [];

		try {
			do {
				const url = `/api/_/tickets/${id}/associated-cis?association_type=${type}&per_page=${PAGE_SIZE}&page=${page}`;
				const resp = await fetch(url);

				if (!resp.ok) {
					console.error(`Failed to fetch associated CIs: ${resp.status} ${resp.statusText}`);
					return results;
				}

				const data = await resp.json();
				results = results.concat(data.data || []);
				totalPages = data.meta?.total_pages || 1;
				page++;
			} while (page <= totalPages);
		} catch (error) {
			console.error('Error fetching associated CIs:', error);
			return results;
		}

		return results;
	}

	getChildTicketsCounts = memberAction({
		path: 'child_tickets_count',
		type: 'GET',
		urlType: 'findRecord'
	});

	replySave = memberAction({
		'path': 'reply',
		'type': 'POST',
		'urlType': 'findRecord'
	});

	promoteToMI = memberAction({
		'path': 'promote_to_mi',
		'type': 'PUT',
		'urlType': 'findRecord'
	});

	demoteMI = memberAction({
		'path': 'demote_mi',
		'type': 'PUT',
		'urlType': 'findRecord'
	});

	notesSave = memberAction({
		'path': 'notes',
		'type': 'POST',
		'urlType': 'findRecord'
	});

	forwardSave = memberAction({
		'path': 'forward',
		'type': 'POST',
		'urlType': 'findRecord'
	});

	saveDraft = memberAction({
		'path': 'reply_draft',
		'type': 'POST'
	});

	clearDraft = memberAction({
		'path': 'reply_draft',
		'type': 'DELETE'
	});

	getDraft = memberAction({
		'path': 'reply_draft',
		'type': 'GET',
		'urlType': 'findRecord'
	});

	replyTemplate = memberAction({
		'path': 'reply-template',
		'type': 'GET',
		'urlType': 'findRecord'
	});

	replyUsingAiMetaInfo = memberAction({
		'path': 'reply-ai/options',
		'type': 'GET',
		'urlType': 'findRecord'
	});

	forwardTemplate = memberAction({
		'path': 'forward-template',
		'type': 'GET',
		'urlType': 'findRecord'
	});

	splitTicket = memberAction({
		'path': 'split_ticket',
		'type': 'POST',
		'urlType': 'findRecord'
	});

	suggestionFeedback = memberAction({
		'path': 'suggestion_feedback',
		'type': 'PUT',
		'urlType': 'findRecord'
	});

	updateProperties = memberAction({
		path: 'quick_action',
		type: 'put',
		urlType: 'findAll'
	});

	relatedSolutions = memberAction({
		path: 'solutions',
		type: 'get',
		urlType: 'findAll'
	})

	getRequestedItems = memberAction({
		path: 'requested_items',
		type: 'get',
		urlType: 'findRecord',
		after(attributes) {
			return attributes.requested_items;
		}
	});

	unarchive = memberAction({
		path: 'unarchive',
		type: 'put',
		urlType: 'findRecord',
	});

	markAsSpam = memberAction({
		path: 'spam',
		type: 'put',
		urlType: 'findRecord',
	});

	updateTaskDependency = memberAction({
		path: 'tasks/update-dependency',
		type: 'put',
		urlType: 'findRecord',
	});

	bulkSpam = collectionAction({
		path: 'spam_multiple',
		type: 'post',
		urlType: 'findAll',
	});

	close = memberAction({ path: 'close', type: 'put', urlType: 'findRecord' });

	bulkClose = collectionAction({
		path: 'close_multiple',
		type: 'post',
		urlType: 'findAll',
	});

	restore = memberAction({
		path: 'restore',
		type: 'put',
		urlType: 'findRecord',
	});

	bulkRestore = collectionAction({
		path: 'restore_multiple',
		type: 'put',
		urlType: 'findAll',
	});

	markAsUnSpam = memberAction({
		path: 'unspam',
		type: 'put',
		urlType: 'findRecord',
	});

	bulkUnSpam = collectionAction({
		path: 'unspam_multiple',
		type: 'post',
		urlType: 'findAll',
	});

	unwatch = collectionAction({
		path: 'unwatch_multiple',
		type: 'put',
	});

	fetchAssociatedAssets = memberAction({
		'path': 'associated_assets',
		'type': 'GET',
		'urlType': 'findRecord'
	});

	detachAsset = memberAction({
		'path': 'detach-asset',
		'type': 'PUT',
		'urlType': 'findRecord'
	});

	disassociate = memberAction({
		'path': 'disassociate-ci',
		'type': 'PUT',
		'urlType': 'findRecord'
	});

	getFreddySuggestionsForResponseSuggester = memberAction({
		'path': 'freddy-suggestions',
		'type': 'GET'
	});

	generateArticleSummary = memberAction({
		'path': 'generate-article-summary',
		'type': 'POST'
	});

	generateTicketSummary = memberAction({
		'path': 'generate-ticket-summary',
		'type': 'POST'
	});

	generateResolutionNotes = memberAction({
		'path': 'generate-resolution-notes',
		'type': 'POST'
	});

	addTimeEntry = memberAction({
		'path': 'time_entries',
		'type': 'POST',
	});

	associateAssets = memberAction({
		'path': 'associate_assets',
		'type': 'PUT',
		'urlType': 'findRecord'
	});

	associateCi = memberAction({
		'path': 'associate-ci',
		'type': 'PUT',
		'urlType': 'findRecord'
	});

	associateImpactedServices = memberAction({
		'path': 'associate-impacted-services',
		'type': 'PUT',
		'urlType': 'findRecord'
	});

	replaceAsset = memberAction({
		'path': 'replace_asset',
		'type': 'PUT',
		'urlType': 'findRecord'
	});

	latestNote = memberAction({
		path: 'latest_note',
		type: 'get',
		urlType: 'findRecord'
	});

	similarIncidents = memberAction({
		path: 'similar-ticket-suggestions',
		type: 'get',
		urlType: 'findRecord'
	});

	similarIncidentsInfo = memberAction({
		path: 'similar-ticket-details',
		type: 'get',
		urlType: 'findRecord'
	});

	similarChanges = memberAction({
		path: 'suggest/initiating-change',
		type: 'get'
	})

	similarChangesInfo = memberAction({
		path: 'suggest/initiating-change/preview',
		type: 'get',
		urlType: 'findRecord',
		after(response) {
			response.changes.forEach((change) => {
				// this is added where change form fields are not available, but the status value is consumed in UI via changes index api
				if (change?.status_name && typeof change?.status_name === 'string') {
					change.status_name_text = change.status_name;
				}
			});
			return response;
		},
	});

	associateChanges = memberAction({
		path: 'changes/associate',
		type: 'put'
	});

	freddyRcaAssociateChanges = memberAction({
		path: 'changes/associate?source=freddy_rca',
		type: 'put'
	});

	childTickets = memberAction({
		'path': 'child-tickets',
		'type': 'GET',
		'urlType': 'findRecord',
		before(attributes) {
			return attributes;
		},
		after(response) {
			return response;
		}
	});

	parentTicket = memberAction({
		'path': 'parent_ticket',
		'type': 'GET',
		'urlType': 'findRecord',
		before(attributes) {
			return attributes;
		},
		after(response) {
			return response;
		}
	});

	suggestedTickets = memberAction({
		'path': 'suggest_child_tickets',
		'type': 'GET',
		'urlType': 'findRecord',
		before(attributes) {
			return attributes;
		},
		after(response) {
			return response;
		}
	});

	suggestedParentTickets = memberAction({
		'path': 'suggest_parent_tickets',
		'type': 'GET',
		'urlType': 'findRecord',
		before(attributes) {
			return attributes;
		},
		after(response) {
			return response;
		}
	});

	associateChildTickets = memberAction({
		'path': 'associate-child-tickets',
		'type': 'POST',
		'urlType': 'findRecord',
		before(attributes) {
			return attributes;
		},
		after(response) {
			return response;
		}
	});

	associateParentTicket = memberAction({
		'path': 'associate-parent-ticket',
		'type': 'POST',
		'urlType': 'findRecord',
		before(attributes) {
			return attributes;
		},
		after(response) {
			return response;
		}
	});

	createChildTicket = memberAction({
		'path': 'create_child_ticket',
		'type': 'POST',
		'urlType': 'findRecord'
	});

	createParentTicket = memberAction({
		'path': 'create_parent_ticket',
		'type': 'POST',
		'urlType': 'findRecord'
	});

	removeChildTicket = memberAction({
		'path': 'remove_child',
		'type': 'DELETE',
		'urlType': 'findRecord',
		before(attributes) {
			return attributes;
		},
		after(response) {
			return response;
		}
	});

	removeParentTicket = memberAction({
		'path': 'remove_parent',
		'type': 'DELETE',
		'urlType': 'findRecord',
		before(attributes) {
			return attributes;
		},
		after(response) {
			return response;
		}
	});

	fetchTabs = memberAction({
		path: 'tabs',
		type: 'GET'
	});

	fetchApprovals = memberAction({
		'path': 'approvals',
		'type': 'GET',
		'urlType': 'findRecord'
	});

	requestApproval = memberAction({
		'path': 'approvals',
		'type': 'POST',
		'urlType': 'findRecord'
	});

	adjacentItems = memberAction({
		path: 'adjacent_tickets',
		type: 'GET',
		'urlType': 'findRecord'
	});

	dropNotifications = memberAction({
		path: 'drop-notifications',
		type: 'PUT',
		'urlType': 'findRecord'
	});

	recordNotifications = memberAction({
		path: 'record-notifications',
		type: 'PUT',
		'urlType': 'findRecord'
	});

	fetchWatchers = memberAction({
		path: 'watchers',
		type: 'GET',
		'urlType': 'findRecord'
	});

	addWatcher = memberAction({
		path: 'watch',
		type: 'POST',
		'urlType': 'findRecord'
	})

	removeWatcher = memberAction({
		path: 'unwatch',
		type: 'PUT',
		'urlType': 'findRecord'
	});

	/** PUT tickets/:id/user-preferences — reply translation toggle (per-ticket user prefs). */
	updateReplyTranslationUserPreferences = memberAction({
		path: 'user-preferences',
		type: 'PUT',
		urlType: 'findRecord'
	});

	/** PUT tickets/:id/detected-language — reply translation target / from_language. */
	updateDetectedLanguage = memberAction({
		path: 'detected-language',
		type: 'PUT',
		urlType: 'findRecord'
	});

	fetchAllActivities = memberAction({
		path: 'activities',
		type: 'GET',
	});

	predecessorAndSuccessorTickets = memberAction({
		'path': 'mappings',
		'type': 'GET',
		before(attributes) {
			return attributes;
		},
		after(response) {
			return response;
		}
	});

	changeDueBy = memberAction({
		'path': 'properties',
		'type': 'PUT'
	});

	getFSAttributes = memberAction({
		'path': 'field-suggestion',
		'type': 'GET'
	});

	recentTickets = memberAction({
		path: "recent_tickets",
		type: "get",
		urlType: "findRecord",
	});

	acknowledgeTicket = memberAction({
		'path': 'acknowledge',
		'type': 'PUT',
		'urlType': "findRecord"
	});

	addOncallResponders = memberAction({
		'path': 'oncall-responders',
		'type': 'POST',
		'urlType': "findRecord"
	});

	getPirTemplate = memberAction({
		path: "post-incident-reports/templates",
		type: "get"
	});

	getPirStatus = memberAction({
		path: 'post-incident-reports/freddy-report-state',
		type: 'get'
	});

	generatePirSummary = memberAction({
		path: 'post-incident-reports/generate-summary',
		type: 'post'
	})

	addSharers = memberAction({
		path: 'sharers',
		type: 'post'
	});

	autoSuggestSharers = memberAction({
		path: 'sharers/auto-suggest',
		type: 'GET'
	})

	//Member action with ticket update API, to avoid all ticket props to be updated in store
	updateResolutionNotes = memberAction({
		type: 'PUT',
		after({ ticket }) {
			return {
				ticket: {//Selectively update the ticket model with the response related to resolution notes alone
					id: ticket.id,
					resolution_notes: ticket.resolution_notes
				}
			}
		}
	});

	generateCopilotReport = memberAction({
		'path': 'generate-copilot-report?type=response_suggester',
		'type': 'POST'
	})

	generateIntentBasedResponseAction(replyOption) {
		return memberAction({
			'path': `reply-suggestion?intent=${replyOption}`,
			'type': 'POST'
		});
	}

	get isActive() {
		return !RESOLVED_STATUSES.includes(this.currentStatus);
	}

	get isActiveSR() {
		return this.isActive && !this.deleted && !this.spam && !this.isUnderApprovalOrApproved;
	}

	get isClosed() {
		return this.currentStatus == DEFAULT_STATUSES.CLOSED;
	}

	get isResolved() {
		return this.currentStatus == DEFAULT_STATUSES.RESOLVED;
	}

	get isChildTicket() {
		return this.hierarchy === CHILD_TICKET.hierarchy;
	}

	get isParentTicket() {
		return this.hierarchy === PARENT_TICKET.hierarchy;
	}

	get isParentSrTicket() {
		return SR_TYPES.includes(this.currentType) && this.isParentTicket;
	}

	get isServiceRequest() {
		return SR_TYPES.includes(this.currentType);
	}

	get isIncident() {
		return this.currentType === INCIDENT;
	}

	get isMajorIncident() {
		return this.type === MAJOR_INCIDENT;
	}

	get currentStatus() {
		let statusChanged = this.hasDirtyAttributes && this.changedAttributes()['status'];
		return statusChanged ? statusChanged[0] : this.status;
	}

	get currentStatusName() {
		let field = this.moduleFields?.ticketFormFields?.findBy('name', 'status');
		return A(field?.choices).findBy('id', this.currentStatus)?.value;
	}

	get currentPriority() {
		let priorityChanged = this.hasDirtyAttributes && this.changedAttributes()['priority'];
		return priorityChanged ? priorityChanged[0] : this.priority;
	}

	get currentPriorityName() {
		let field = this.moduleFields?.ticketFormFields?.findBy('name', 'priority');
		return A(field?.choices).findBy('id', this.currentPriority)?.value;
	}

	get currentSource() {
		let sourceChanged = this.hasDirtyAttributes && this.changedAttributes()['source'];
		return sourceChanged ? sourceChanged[0] : this.source;
	}

	get isFirehydrantSource() {
		return this.source === FIREHYDRANT_SOURCE_ID;
	}

	get currentType() {
		let typeChanged = this.hasDirtyAttributes && this.changedAttributes()['type'];
		return typeChanged ? typeChanged[0] : this.type;
	}

	get lastConversation() {
		let sortedConversations = this.conversations.sortBy('createdAt', 'id');
		return sortedConversations.lastObject;
	}

	get isSharedWithoutModuleAccess() {
		return this.shareableEntity.isSharedWithoutModuleAccess(this, ['manage_tickets']);
	}

	get detectedLanguage() {
		return this.ticketLang;
	}

	get skillIntent() {
		return this.skillId && this.skill?.intent;
	}

	get skillEntities() {
		return this.skillId && this.skill?.entities;
	}

	set detectedLanguage(value) {
		this.ticketLang = value;
	}
}
