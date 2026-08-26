import Model from '@ember-data/model';
import { attr } from '@ember-data/model';
import { belongsTo } from 'ember-data/relationships';
import { fragment } from 'ember-data-model-fragments/attributes';
import TimeUtil from 'freshservice/utils/time-util';

export default class TimeEntryModel extends Model {

	@attr("date") createdAt;
	@attr("date") updatedAt;
	@attr("date") startTime;
	@attr("iso-date", { nullOnEmpty: true }) executedAt;

	@attr("boolean") timerRunning;
	@attr("boolean") billable;

	@attr("hours") timeSpent;
	@attr("string") note;

	@attr("number") taskId;
	@attr("number") agentId;

	//'itTaskId' added for marketplace data API
	@attr('number', { readOnly: true }) itTaskId;

	@fragment('fragments/time-entry/custom-field', {
		defaultValue() {
			return {}
		}
	}) customFields;

	get timeSpentInSecs() {
		const timeInSecs = TimeUtil.getSecondsFromTimeString(this.timeSpent);
		if(this.timerRunning) {
			return timeInSecs + TimeUtil.getDiffFromNowAsSeconds(this.startTime)
		} else {
			return timeInSecs;
		}
	}

	get isFullyLoaded() {
		return this.taskId !== undefined
	}

	@belongsTo('agent', { async: false }) agent;
	@belongsTo('ticket', { async: false }) ticket;
	@belongsTo('problem', { async: false }) problem;
	@belongsTo('task', { async: false }) task;

	// To add in future relationships
	// belongsTo change
	// belongsTo release
}
