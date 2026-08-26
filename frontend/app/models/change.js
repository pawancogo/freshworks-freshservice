import Model, { attr, belongsTo, hasMany } from '@ember-data/model';

import { A } from '@ember/array';
import { camelize } from '@ember/string';
import { get, computed } from '@ember/object';
import { alias } from '@ember/object/computed';
import { inject as service } from '@ember/service';

import macro from 'macro-decorators';
import { memberAction, collectionAction } from 'ember-api-actions';

import Copyable from 'ember-data-copyable';

import { APPROVAL_ID_BY_KEY, APPROVAL_TRANS_PATH_BY_ID } from 'freshservice/constants/common/approvals';
import { REQUESTER_FIELD_TRANSFORM_CONFIG } from 'freshservice/constants/fields';
import { RESOLVED_STATUSES } from 'freshservice/constants/changes/summary-constants';

const fieldsFetched = 'moduleFields.moduleFieldsLoadTracker.changeFieldsLoaded';

function getField(name) {
	return macro({
		get() {
			if (get(this, fieldsFetched)) {
				let field = this.moduleFields.changeFormFields.findBy('name', name);
				// using `camelize` function to get the correct value for `_underscore` contained fields. eg. `change_type` => `changeType`
				return field && A(field.choices).findBy('id', this[`${camelize(name)}`])?.value;
			}
		},
	});
}

function getApprovalStatusName() {
	return macro({
		get() {
			return this.intl.t(APPROVAL_TRANS_PATH_BY_ID[this.approvalStatus || APPROVAL_ID_BY_KEY['not_requested']]);
		},
	});
}

export default class ChangeModel extends Model.extend(Copyable) {
	@service moduleFields;
	@service intl;

	@attr("string") subject;
	@attr("string") humanDisplayId;
	@attr("number") displayId;
	// temp alias will remove the attribute after data is sent from backend
	@alias('id') displayID;
	@attr("string") description;
	@attr("string") descriptionText;
	@attr("string") category;
	@attr("string") subCategory;
	@attr("string") itemCategory;
	@attr('number') status;
	@attr('number') priority;
	@attr('string') priorityName;
	@attr('number') changeType;
	@attr('string') approvalStatus;
	@attr('string') resolutionTimeTaken;
	@attr('number') risk;
	@attr('number') impact;
	@attr('number') stateFlowId;
	@attr('number') groupId;
	@attr('number') ownerId;
	@attr('number') departmentId;
	@attr('string') departmentName;
	@attr('auto-complete', REQUESTER_FIELD_TRANSFORM_CONFIG) requesterId;
	@attr('number') agentId;
	@alias('agentId') responderId;
	// setNullOnEmpty without this flag the clear api response will deserialize into model as 'undefined' causing tracking issues
	@attr('iso-date', { nullOnEmpty: true, setNullOnEmpty: true }) plannedStartDate;
	@attr('iso-date', { nullOnEmpty: true, setNullOnEmpty: true }) plannedEndDate;
	@attr('string') plannedEffort;
	@attr('date', { readOnly: true }) createdAt;
	@attr('date', { readOnly: true }) updatedAt;
	@attr('boolean',{ defaultValue: false }) syncWlm;
	@attr('boolean', { readOnly: true }) isEditable;
	@attr('boolean', { readOnly: true }) deleted;
	@attr('number') workspaceId;
	@attr('number') changeWindowId;
	@attr('number') associatedIncidentCount;
	@attr('number') associatedProblemCount;
	@alias('changeWindowId') maintenanceWindowId;
	@attr('number') changeId;
	@attr('number', { defaultValue: 0 }) tasksDependencyType;
	@attr('iso-date', { setNullOnEmpty: true }) dueBy;
	@attr('boolean', { defaultValue: false, readOnly: true }) forceAuthenticated;

	@attr([]) cabMeetingIds;
	@hasMany('cloudFile', { async: false, inverse: null }) cloudFiles;
	// only permissions which cannot be computed in local, API will send it
	@attr({}) permissions;

	@attr() tags;
	@attr('auto-complete', REQUESTER_FIELD_TRANSFORM_CONFIG) requestedFor;
	@attr() assets;
	@attr('raw', { defaultValue: () => A([]) }) cloudAttachments;
	@attr('raw', { defaultValue: () => A([]) }) sharedAttachmentIds;

	// D42 CI IDs - used for template data and form submission when D42 is enabled
	@attr('raw', { defaultValue: () => A([]) }) deviceIds;
	@attr('raw', { defaultValue: () => A([]) }) assetIds;
	@attr('raw', { defaultValue: () => A([]) }) resourceIds;
	@attr('raw', { defaultValue: () => A([]) }) businessappIds;

	// Time entries related attrs
	@attr() timerActiveAgents;
	@attr() stats;
	@attr('string', { readOnly: true }) totalTimeSpent;

	@attr('raw', {
		defaultValue() {
			return {};
		}
	}) customFields;

	// For rendering deleted status in summary
	@attr({}, { readOnly: true }) summaryStatus;

	// Used for scopedPrivileges changes on property form
	@attr({}, { readOnly: true }) meta;

	@attr('raw', {
		defaultValue() {
			return {
				custom_fields: {}
			};
		}
	}) planningFields;

	// Market place specific attributes
	@attr([], { readOnly: true }) assocAssets;
	@attr('raw', { readOnly: true }) ccEmail;
	@attr('number', { readOnly: true }) emailConfigId;
	@attr('number', { readOnly: true }) approvalType;
	@attr('number', { readOnly: true }) assocReleaseId;
	@attr('number', { readOnly: true }) businessCalendarId;
	@attr('number', { readOnly: true }) escalationLevel;
	@attr('string', { readOnly: true }) groupName;
	@attr('number', { readOnly: true }) importId;
	@attr('boolean', { readOnly: true }) isEscalated;
	@attr('boolean', { readOnly: true }) manualDueby;
	@attr('string', { readOnly: true }) ownerName;
	@attr('boolean', { readOnly: true }) planned;
	@attr('number', { readOnly: true }) projectId;
	@attr('number', { readOnly: true }) slaPolicyId;
	@attr('number', { readOnly: true }) stateFlowId;
	@attr([], { readOnly: true }) stateTraversal;
	@attr('boolean', { readOnly: true }) trashed;
	@attr('number', { readOnly: true }) wfEventId;
	@attr({}, { readOnly: true }) associatedCisAndServicesIds;

	@computed(fieldsFetched, 'impact')
	@getField('impact')
	impactName;

	@computed(fieldsFetched, 'risk')
	@getField('risk')
	riskName;

	@computed(fieldsFetched, 'changeType')
	@getField('change_type')
	changeTypeName;

	@computed('approvalStatus')
	@getApprovalStatusName()
	approvalStatusName;

	@computed(fieldsFetched, 'status')
	@getField('status')
	statusName;

	// the computed statusName requires the change field API to be resolved
	// In certain API the response gives the exact text, like "Open", which can be directly consumed without fields
	@attr('string') statusNameText;

	/* ----- Relationships ----- */

	@belongsTo('ticket', {async: false}) ticket;
	@belongsTo('agent', { async: false }) agent;
	@belongsTo('requester', { async: false }) requester;
	@belongsTo('maintenance-window', { async: false }) maintenanceWindow;
	@belongsTo('department', { async: false }) department;
	@belongsTo('group', { async: false }) group;
	@belongsTo('user', { async: false }) owner;
	@belongsTo('workspace', { async: false }) workspace;
	@belongsTo('release', { async: false }) release;

	@hasMany('attachment', { async: false, inverse: null }) attachments;
	@hasMany('associated-asset', { async: false }) associatedAssets;
	@hasMany('task', { async: false }) tasks;
	@hasMany('change-planning-field', { async: false }) changePlanningFields;
	@hasMany('time-entry', { async: false }) timeEntries;

	/* ----- Getters, Functions ----- */

	currentAttributeValue(attributeName) {
		let attributeChanged = this.hasDirtyAttributes && this.changedAttributes()[attributeName];
		return attributeChanged ? attributeChanged[0] : this[attributeName];
	}

	get isActive() {
		return !RESOLVED_STATUSES.includes(this.currentStatus);
	}

	get currentPriority() {
		return this.currentAttributeValue('priority');
	}

	get currentPriorityName() {
		let field = this.moduleFields?.changeFormFields?.findBy('name', 'priority');
		return A(field?.choices).findBy('id', this.currentPriority)?.value;
	}

	get currentStatus() {
		return this.currentAttributeValue('status');
	}

	get currentPlannedStartDate() {
		return this.currentAttributeValue('plannedStartDate')
	}

	get currentPlannedEndDate() {
		return this.currentAttributeValue('plannedEndDate')
	}

	get currentDueBy() {
		return this.currentAttributeValue('dueBy');
	}

	get selectedStatusName() {
		let field = this.moduleFields?.changeFormFields?.findBy('name', 'status');
		return A(field?.choices).findBy('id', this.status)?.value;
	}

	async fetchAssociatedCisByType(type) {
		const PAGE_SIZE = 100;
		let page = 1;
		let results = [];
		let totalPages = 1;
		const id = this.id;
		if (!id) return [];
		
		try {
			do {
				const url = `/api/_/changes/${id}/associated-cis?association_type=${type}&per_page=${PAGE_SIZE}&page=${page}`;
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

	/* ----- Member/Collection Actions ----- */

	delete = memberAction({
		path: '',
		type: 'DELETE'
	});

	restore = memberAction({
		path: 'restore',
		type: 'PUT',
		urlType: 'findRecord'
	});

	bulkRestore = collectionAction({
		path: 'restore-multiple',
		type: 'PUT',
		urlType: 'findAll',
	});

	unwatch = collectionAction({
		path: 'unwatch-multiple',
		type: 'PUT',
	});

	updateProperties = memberAction({
		path: 'quick-action',
		type: 'PUT',
		urlType: 'findAll'
	});

	fetchWatchers = memberAction({
		path: 'watchers',
		type: 'GET',
		urlType: 'findRecord'
	});

	addWatcher = memberAction({
		path: 'watchers',
		type: 'POST',
		urlType: 'findRecord'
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

	fetchSolutions = memberAction({
		'path': 'solutions',
		'type': 'GET'
	});

	fetchProblems = memberAction({
		path: 'problems',
		type: 'GET'
	});

	fetchTickets = memberAction({
		path: 'tickets',
		type: 'GET'
	})

  fetchAllActivities = memberAction({
		path: 'activities',
		type: 'GET'
	});

	changeDueBy = memberAction({
		type: 'PATCH',
		after({ change }) {
			return { change: { id: change.id, due_by: change.due_by } };
		}
	});

	updateChangeWindow = memberAction({
		type: 'PATCH',
		before() {
			return {
				change_window_id: this.changeWindowId
			};
		},
		after({ change }) {
			return {
				change: {
					id: change.id, change_window_id: change.change_window_id,
					planned_start_date: change.planned_start_date,
					planned_end_date: change.planned_end_date,
					maintenance_window: change.maintenance_window || null
				}
			}
		}
	});

	fetchAssociatedAssets = memberAction({
		'path': 'assets',
		'type': 'GET',
		'urlType': 'findRecord'
	});

	associateAssets = memberAction({
		'path': 'assets/associate',
		'type': 'PUT',
		'urlType': 'findRecord'
	});

	associateCi = memberAction({
		'path': 'associate-ci',
		'type': 'PUT',
		'urlType': 'findRecord'
	});

	associateImpactedServices = memberAction({
		'path': 'assets/associate',
		'type': 'PUT',
		'urlType': 'findRecord'
	});

	fetchAssociatedImpactedServices = memberAction({
		'path': 'assets?filter=impacted_services',
		'type': 'GET',
		'urlType': 'findRecord'
	});

	detachAsset = memberAction({
		'path': 'assets/detach',
		'type': 'PUT',
		'urlType': 'findRecord'
	});

	disassociate = memberAction({
		'path': 'disassociate-ci',
		'type': 'PUT',
		'urlType': 'findRecord'
	});

	fetchChangeStatuses = memberAction({
		path: 'fetch_change_status_values',
		type: 'GET'
	});

	addTimeEntry = memberAction({
		path: 'time_entries',
		type: 'POST'
	});

	adjacentItems = memberAction({
		path: 'get-adjacent-items',
		type: 'GET',
		'urlType': 'findRecord'
	});

  updateTaskDependency = memberAction({
		path: 'tasks/update-dependency',
		type: 'put',
		urlType: 'findRecord',
  });
}
