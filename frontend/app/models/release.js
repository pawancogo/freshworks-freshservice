import { attr, belongsTo, hasMany } from '@ember-data/model';
import { memberAction, collectionAction } from 'ember-api-actions';
import macro from 'macro-decorators';
import { get, computed } from '@ember/object';
// eslint-disable-next-line ember/no-computed-properties-in-native-classes
import { alias } from '@ember/object/computed';
import { inject as service } from '@ember/service';
import { A } from '@ember/array';
import { camelize } from '@ember/string';

import TrackRelationshipBase from './base/track-relationship-base';

const fieldsFetched = 'moduleFields.moduleFieldsLoadTracker.releaseFieldsLoaded';

function getField(name) {
	return macro({
		get() {
			if (get(this, fieldsFetched)) {
				let field = this.moduleFields.releaseFormFields.findBy('name', name);
				// using `camelize` function to get the correct value for `_underscore` contained fields.
				return field && A(field.choices).findBy('id', this[`${camelize(name)}`])?.value;
			}
		},
	});
}
export default class ReleaseModel extends TrackRelationshipBase {
	@service moduleFields;

	@attr('string') subject;
	@attr('string') description;
	@attr('string') descriptionText;
	@attr('string') humanDisplayId;
	@attr('number') displayId;
	// temp alias will remove the attribute after data is sent from backend
	@alias('id') displayID;
	@attr('number') releaseId;
	@attr('string') statusCategory;
	@attr('string') category;
	@attr('string') subCategory;
	@attr('string') itemCategory;
	@attr('number') status;
	@attr('number') priority;
	@attr('string') priorityName;
	@attr('number') groupId;
	@attr('number') ownerId;
	@attr('number') agentId;
	@alias('agentId') responderId;
	@attr('number') releaseType;
	@attr('string') releaseTypeName;
	@attr('number') departmentId;
	@attr('number') requesterId;
	@attr('iso-date') plannedStartDate;
	@attr('iso-date') plannedEndDate;
	@attr('string') plannedEffort;

	// Specific only to 'Completion' status transition, other wise will be equivalent to planned start & end dates
	@attr('iso-date') workStartDate;
	@attr('iso-date') workEndDate;

	@attr('boolean', { readOnly: true }) isEditable;
	@attr('boolean', { readOnly: true }) deleted;
	@attr('boolean') syncWlm;
	@attr('number') workspaceId;
	@attr('date', { readOnly: true }) createdAt;
	@attr('date', { readOnly: true }) updatedAt;
	@attr('boolean', { readOnly: true }) deleted;
	@attr('number', { defaultValue: 0 }) tasksDependencyType;

	// Used for scopedPrivileges changes on property form
	@attr({}, { readOnly: true }) meta;

	@attr('raw', {defaultValue() { return {}} }) customFields;
	@attr() assets;
	
	// D42 CI IDs - used for template data and form submission when D42 is enabled
	@attr('raw', { defaultValue: () => A([]) }) deviceIds;
	@attr('raw', { defaultValue: () => A([]) }) assetIds;
	@attr('raw', { defaultValue: () => A([]) }) resourceIds;
	@attr('raw', { defaultValue: () => A([]) }) businessappIds;
	
	@attr('raw', { defaultValue: () => A([]) }) cloudAttachments;
	@hasMany('cloudFile', { async: false, inverse: null }) cloudFiles;
	// only permissions which cannot be computed in local, API will send it
	@attr({}) permissions;


	// Time entries related attrs
	@attr() timerActiveAgents;
	@attr('string', { readOnly: true }) totalTimeSpent;

	// For rendering deleted status in summary
	@attr({}, { readOnly: true }) summaryStatus;

	@computed(fieldsFetched, 'status')
	@getField('status')
	statusName;

	// the computed statusName requires the release form field API to be resolved
	// In certain API the response gives the exact text, like "Open", which can be directly consumed without fields
	@attr('string') statusNameText;

	@belongsTo('agent', { async: false }) agent;
	@belongsTo('group', { async: false }) group;
	@belongsTo('department', { async: false }) department;
	@belongsTo('workspace', { async: false }) workspace;
	@belongsTo('requester', { async: false }) requester;

	@hasMany('task', { async: false }) tasks;
	@hasMany('note', { async: false }) notes;
	@hasMany('attachment', { async: false, inverse: null }) attachments;
	@hasMany('time-entry', { async: false }) timeEntries;
	@hasMany('release-planning-field', { async: false }) releasePlanningFields;
	@hasMany('associated-asset', { async: false }) associatedAssets;
	@attr({}, { readOnly: true }) associatedCisAndServicesIds;

	@attr('raw', { defaultValue() { } }) planningFields;

	// For rendering deleted status in summary
	@attr({}, { readOnly: true }) summaryStatus;

	/* ----- Getters, Functions ----- */

	currentAttributeValue(attributeName) {
		let attributeChanged = this.hasDirtyAttributes && this.changedAttributes()[attributeName];
		return attributeChanged ? attributeChanged[0] : this[attributeName];
	}

	get currentPriority() {
		return this.currentAttributeValue('priority');
	}

	get currentPriorityName() {
		let field = this.moduleFields?.releaseFormFields?.findBy('name', 'priority');
		return A(field?.choices).findBy('id', this.currentPriority)?.value;
	}

	get currentStatus() {
		return this.currentAttributeValue('status');
	}

	get currentPlannedStartDate() {
		return this.currentAttributeValue('plannedStartDate')
	}

	get currentPlannedEndDate() {11
		return this.currentAttributeValue('plannedEndDate')
	}

	/* ----- Member/Collection Actions ----- */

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
		type: 'put',
		urlType: 'findAll'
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

	fetchNotes = memberAction({
		path: 'notes',
		type: 'GET'
	});

	fetchAllActivities = memberAction({
		path: 'activities',
		type: 'GET'
	});

	fetchAssociatedAssets = memberAction({
		'path': 'assets',
		'type': 'GET',
		'urlType': 'findRecord'
	});

	fetchTabs = memberAction({
		path: 'tabs',
		type: 'GET'
	});

	addTimeEntry = memberAction({
		'path': 'time_entries',
		'type': 'POST',
	});

	addWatcher = memberAction({
		'path': 'watchers',
		'type': 'POST',
		'urlType': 'findRecord'
	});

	adjacentItems = memberAction({
		path: 'adjacent-items',
		type: 'GET',
		'urlType': 'findRecord'
	});

	fetchWatchers = memberAction({
		path: 'watchers',
		type: 'GET',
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

	updateTaskDependency = memberAction({
		path: 'tasks/update-dependency',
		type: 'put',
		urlType: 'findRecord',
	});
}
