import Model from '@ember-data/model';
import attr from 'ember-data/attr';
import { get } from '@ember/object';
import { belongsTo } from 'ember-data/relationships';
import { reads, alias } from '@ember/object/computed';
import { memberAction } from 'ember-api-actions';
import { validator, buildValidations } from 'ember-cp-validations';

let Validations = buildValidations({
	startDate: validator('date', {
		onOrBefore: reads('model.dueBy'),
		allowBlank: true
	}),

	dueBy: validator('date', {
		onOrAfter: reads('model.startDate'),
		allowBlank: true
	}),
	projectId: validator('presence', true),
  title: validator('presence', true),
	issueTypeId: validator('presence', true),
  reporterId: validator('presence', true)
});

export default class IssueModel extends Model.extend(Validations) {
	@attr('string') description;
	@attr('string') title;
	@attr('string') status;
	@attr('string') statusCategory;
	@attr('string') issueType;

	@attr('string') ownerEmail;
	@attr('string') key;
	@attr('string') effort;


	@attr('date', { readOnly: true }) createdAt;
	@attr('date', { readOnly: true }) updatedAt;
	@attr('iso-date') startDate;
	@attr('iso-date') dueBy;
	@attr('date') statusChangedAt;

	@attr('number') position;
	@attr('number') ownerId;
	@attr('number') issueTypeId;
	@attr('number') reporterId;
	@attr('number') priorityId;
	@attr('number') statusId;
	@attr('number') storyPoints;
	@attr('number') epicId;
	@attr('number') releaseId;
	@attr('number') sprintId;
	@attr('number') effortInMinutes;
	@attr('number') fsOwnerId;
	@attr('string') projectId;
	@attr('string') formId;
	@attr('boolean') skipResourceCalendarSync;
	@attr('boolean', { readOnly: true }) isEditable;
	@attr([]) statuses;
	@attr([]) priorities;
	@attr('raw', {
		defaultValue() {
			return {}
		}
	}) customField;

	@alias('startDate') plannedStartDate;
	@alias('dueBy') plannedEndDate;

	@belongsTo('user', { async: true }) owner;
	@belongsTo('user', { async: false }) reporter;
	@belongsTo('project', { async: true }) project;
	@belongsTo('user', { async: true }) fsOwner;
	@belongsTo('project-task-form', { async: false }) form;
	@belongsTo('project-task-status', { async: false }) status;
	@belongsTo('project-task-priority', { async: false }) priority;

	get projectKey() {
		return this.key.split('-')[0];
	}

	// constructing the path in adapters
	updateProperties = memberAction({
		path: '',
		type: 'put',
		urlType: 'updateRecord',
		before(attributes) {
			return {
				project_key: get(this.project, 'key'),
				issue_id: +this.id,
				issue: {
					owner_id: attributes.sub_value ? +attributes.sub_value : null
				}
			};
		}
	});
}
