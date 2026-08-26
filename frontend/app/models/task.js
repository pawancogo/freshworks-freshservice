import Model from '@ember-data/model';
import attr from 'ember-data/attr';
import { alias } from '@ember/object/computed';
import { belongsTo } from '@ember-data/model';
import { memberAction } from 'ember-api-actions';
import { inject as service } from '@ember/service';
import { fragment } from 'ember-data-model-fragments/attributes';
import { validator } from 'ember-cp-validations';

export const TASK_MODEL_VALIDATORS = {
	description: {
		validators: [
			validator('length', {
				min: 0,
				max: 65530
			})
		]
	},
	dueDate: {
		validators: [
			validator('date', {
				allowBlank: false
			}),
			validator('date-time-validator')
		]
	}
};

export default class TaskModel extends Model {
	@service currentUser;

	@attr("string") humanDisplayId;
	@attr("string") taskableHumanDisplayId;
	@attr("string") title;
	@attr("string", { defaultValue: "" }) description;
	@attr("string") plannedEffort;
	@attr("string") taskableType;
	@attr("string") taskableDisplayId;
	@attr() taskableId;
	@attr("string") statusName; // fetching status name directly from BE as project tasks can have custom statuses

	@attr("date", { readOnly: true }) createdAt;
	@attr("date", { readOnly: true }) closedAt;
	@attr("iso-date", { nullOnEmpty: true }) dueDate;
	@attr("iso-date", { nullOnEmpty: true }) plannedStartDate;
	@attr("iso-date", { nullOnEmpty: true }) plannedEndDate;
	@attr("iso-date", { nullOnEmpty: true }) olaStoppedAt;
	@attr() agent;
	@attr() group;

	@attr("number") workspaceId;
	@attr("number") ownerId;
	@attr("number") displayId;
	@attr("number") groupId;
	@attr("number") status;
	@attr("number") notifyBefore;
	@attr('number') workspaceId;
	@attr('number') stackRank;
	@attr("boolean", { defaultValue: false, readOnly: true }) isEditable;
	@attr({}) taskable;

	@attr("boolean", { defaultValue: false }) deleted;
	@attr("boolean", { defaultValue: false, readOnly: true }) projectTask;
	@attr("boolean", { defaultValue: false }) addToGoogle;
	@attr('boolean') syncWlm;

	// Marketplace specific attributes
	@attr('number', { readOnly: true }) userId;
	@attr('date', { readOnly: true }) updatedAt;

	@alias('dueDate') dueBy;
	@alias('olaStoppedAt') olaPaused;

	@fragment('fragments/entity-task/customField', {
		defaultValue() {
			return {
			}
		}
	}) customField;

	get canAllowModify() {
		// used in list page for privilege checks
		const agentOwns = (this.ownerId && (this.ownerId === this.currentUser.userId));
		const groupOwns = (this.groupId && (this.currentUser.groups.includes(this.groupId)))
		return agentOwns || groupOwns;
	}

	get isNotFullyLoaded() {
		// since notifyBefore data is not sent on list api, its not fully loaded until show api call is made
		return (this.notifyBefore === undefined);
	}

	updateProperties = memberAction({
		path: 'quick_action',
		type: 'patch',
		urlType: 'findAll'
	});

	@belongsTo('user', { async: true }) owner;
	@belongsTo('ticket', { async: false }) ticket;
	@belongsTo('problem', { async: false }) problem;
	@belongsTo('change', { async: false }) change;
	@belongsTo('workspace', { async: false }) workspace;
}
