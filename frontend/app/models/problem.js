import { attr, belongsTo, hasMany } from '@ember-data/model';
import macro from 'macro-decorators';

import { A } from '@ember/array';
import { get, computed } from '@ember/object';
import { alias } from '@ember/object/computed';
import { inject as service } from '@ember/service';
import { memberAction, collectionAction } from 'ember-api-actions';

import TrackRelationshipBase from './base/track-relationship-base';

import { REQUESTER_FIELD_TRANSFORM_CONFIG } from 'freshservice/constants/fields';

const fieldsFetched = 'moduleFields.moduleFieldsLoadTracker.problemFieldsLoaded';

function getField(name) {
	return macro({
		get() {
			if (get(this, fieldsFetched)) {
				let field = this.moduleFields.problemFormFields.findBy('name', name);
				return field && A(field.choices).findBy('id', this[`${name}`])?.value;
			}
		},
	});
}

export default class ProblemModel extends TrackRelationshipBase {
	@service moduleFields;

	@attr('string') subject;
	@attr('string') humanDisplayId;
	@attr('number') displayId;
	// temp alias will remove the attribute after data is sent from backend
	@alias('id') displayID;
	@attr('string') description;
	@attr('string') descriptionText;
	@attr('string') category;
	@attr('string') subCategory;
	@attr('string') itemCategory;
	@attr('number') status;
	@attr('number') priority;
	@attr('string') priorityName;
	@attr('number') impact;
	@attr('number') groupId;
	@attr('number') ownerId;
	@attr('number') departmentId;
	@attr('auto-complete', REQUESTER_FIELD_TRANSFORM_CONFIG) requesterId;
	@attr('number') agentId;
	@alias('agentId') responderId;
	@attr('iso-date') plannedStartDate;
	@attr('iso-date') plannedEndDate;
	@attr('string') plannedEffort;
	@attr('iso-date') dueBy;
	@attr('date', { readOnly: true }) createdAt;
	@attr('date', { readOnly: true }) updatedAt;
	@attr('boolean') syncWlm;
	@attr('boolean', { readOnly: true }) isEditable;
	@attr('boolean', { readOnly: true }) deleted;
	@attr('number') workspaceId;
	@attr('boolean') knownError;
	@attr('number') problemId;
	@attr('number', { defaultValue: 0 }) tasksDependencyType;
	@attr('string') resolutionTimeTaken;
	@attr() stats;
	@attr('array') ticketIds;

	// Time entries related attrs
	@attr() timerActiveAgents;
	@attr('string', { readOnly: true }) totalTimeSpent;

	@attr() tags;
	@attr('auto-complete', REQUESTER_FIELD_TRANSFORM_CONFIG) requestedFor;
	@attr() assets;
	
	// D42 CI IDs - used for template data and form submission when D42 is enabled
	@attr('raw', { defaultValue: () => A([]) }) deviceIds;
	@attr('raw', { defaultValue: () => A([]) }) assetIds;
	@attr('raw', { defaultValue: () => A([]) }) resourceIds;
	@attr('raw', { defaultValue: () => A([]) }) businessappIds;
	
	@hasMany('cloudFile', { async: false, inverse: null }) cloudFiles;
	@attr('raw', { defaultValue: () => A([]) }) cloudAttachments;
	@attr('raw', {
		defaultValue() {
			return {};
		}
	}) customFields;

	// only permissions which cannot be computed in local, API will send it
	@attr({}) permissions;

	// For rendering deleted status in summary
	@attr({}, { readOnly: true }) summaryStatus;

	// Used for scopedPrivileges changes on property form
	@attr({}, { readOnly: true }) meta;

	@attr('raw', {
		defaultValue() {}
	}) planningFields;

	@computed(fieldsFetched, 'impact')
	@getField('impact')
	impactName;

	@computed(fieldsFetched, 'status')
	@getField('status')
	statusName;

	// the computed statusName requires the problem field API to be resolved
	// In certain API the response gives the exact text, like "Open", which can be directly consumed without fields
	@attr('string') statusNameText;

	/* ----- Relationships ----- */

	@belongsTo('ticket', { async: false }) ticket;
	@belongsTo('agent', { async: false }) agent;
	@belongsTo('requester', { async: false }) requester;
	@belongsTo('department', { async: false }) department;
	@belongsTo('group', { async: false }) group;
	@belongsTo('user', { async: false }) owner;
	@belongsTo('workspace', { async: false }) workspace;

	@hasMany('attachment', { async: false, inverse: null }) attachments;
	@hasMany('time-entry', { async: false }) timeEntries;
	@hasMany('cloudFile', { async: false, inverse: null }) cloudFiles;
	@hasMany('note', { async: false }) notes;
	@hasMany('associated-asset', { async: false }) associatedAssets;
	@hasMany('task', { async: false }) tasks;
	@hasMany('article', { async: false }) articles;
	@hasMany('problem-planning-field', { async: false }) problemPlanningFields;
	@attr({}, { readOnly: true }) associatedCisAndServicesIds;

	/* ----- Getters, Functions ----- */

	currentAttributeValue(attributeName) {
		let attributeChanged = this.hasDirtyAttributes && this.changedAttributes()[attributeName];
		return attributeChanged ? attributeChanged[0] : this[attributeName];
	}

	get currentPriority() {
		return this.currentAttributeValue('priority');
	}

	get currentPriorityName() {
		let field = this.moduleFields?.problemFormFields?.findBy('name', 'priority');
		return A(field?.choices).findBy('id', this.currentPriority)?.value;
	}

	get currentStatus() {
		return this.currentAttributeValue('status');
	}

	get selectedStatusName() {
		let field = this.moduleFields?.problemFormFields?.findBy('name', 'status');
		return A(field?.choices).findBy('id', this.status)?.value;
	}

	get currentDueBy() {
		return this.currentAttributeValue('dueBy');
	}

	/* ----- Member/Collection Actions ----- */

	updateKnownError = memberAction({
		type: 'PUT',
		urlType: 'findRecord',
		after({ problem }) {
			return { problem: { id : problem.id, known_error : problem.known_error  } };
		}
	});

	fetchNotes = memberAction({
		path: 'notes',
		type: 'GET'
	});

	fetchTabs = memberAction({
		path: 'tabs',
		type: 'GET'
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
		type: 'put',
		urlType: 'findAll',
	});

	unwatch = collectionAction({
		path: 'unwatch-multiple',
		type: 'put',
	});

	updateProperties = memberAction({
		path: 'quick-action',
		type: 'put',
		urlType: 'findAll'
	});

	fetchAllActivities = memberAction({
		path: 'activities',
		type: 'GET'
	});

	fetchSolutions = memberAction({
		'path': 'solutions',
		'type': 'GET'
	});
	
	addTimeEntry = memberAction({
		path: 'time_entries',
		type: 'POST'
	});

	updateTaskDependency = memberAction({
		path: 'tasks/update-dependency',
		type: 'put',
		urlType: 'findRecord',
	});

	changeDueBy = memberAction({
		type: 'PATCH'
	});

	adjacentItems = memberAction({
		path: 'adjacent-items',
		type: 'GET',
		'urlType': 'findRecord'
	});
}
