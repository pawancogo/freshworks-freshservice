import { workspaceUrlPrefix } from 'freshservice/utils/workspace';
import OcsAdapter from './ocs';

export default class ShiftAdapter extends OcsAdapter {
	namespace = `oncall/${workspaceUrlPrefix(true)}`;

	urlForCreateRecord(modelName, snapshot) {
		let scheduleId = snapshot.adapterOptions['schedule_id'];
		let shiftUrl = `${this.host}/${this.namespace}/schedules/${scheduleId}/shifts`;
		if (snapshot.adapterOptions['mode'] == 'create') {
			return shiftUrl;
		}
	}

	urlForFindRecord(id, modelName, snapshot) {
		let scheduleId = snapshot.adapterOptions['schedule_id'];
		return `${this.host}/${this.namespace}/schedules/${scheduleId}/shifts/${id}`;
	}

	urlForUpdateRecord(id, modelName, snapshot) {
		let scheduleId = snapshot.adapterOptions['schedule_id'];
		let shiftUrl = `${this.host}/${this.namespace}/schedules/${scheduleId}/shifts/${id}`;
		if (snapshot.adapterOptions['mode'] == 'edit') {
			return shiftUrl;
		}
	}

	urlForDeleteRecord(id, modelName, snapshot) {
		let scheduleId = snapshot.adapterOptions['schedule_id'];
		let shiftUrl = `${this.host}/${this.namespace}/schedules/${scheduleId}/shifts/${id}`;
		if (snapshot.adapterOptions['mode'] == 'delete') {
			return shiftUrl;
		}
	}

	ajaxOptions(url, type, options) {
		let hash = super.ajaxOptions(url, type, options);
		if (type !== 'GET') {
			hash.headers = { ...hash.headers, ...this.headers };
		}
		return hash;
	}

	/**
	 * Builds the base shift URL for a given schedule and shift
	 * @param {Object} snapshot - The snapshot containing record data
	 * @param {String} requestType - The requestType of member action
	 * @returns {string} Base URL for shift operations
	 */
	buildBaseShiftUrl(snapshot, requestType) {
		const scheduleId = snapshot.record.schedule.get('id');
		const shiftId = snapshot.record.id;
		const baseUrl = `${this.host}/${this.namespace}/schedules/${scheduleId}/shifts`;
		if (requestType !== 'default-reminder-preferences') {
			return `${baseUrl}/${shiftId}`;
		}
		return baseUrl;
	}

	/**
	 * Handles URL construction for member actions that require nested schedule/shift path
	 * @param {*} modelName
	 * @param {*} id
	 * @param {*} snapshot
	 * @param {*} requestType
	 * @returns {string} Complete URL for the request
	 */
	buildURL(modelName, id, snapshot, requestType) {
		const memberActionTypes = [
			'override',
			'reminder-preferences',
			'default-reminder-preferences',
		];
		if (memberActionTypes.includes(requestType)) {
			return this.buildBaseShiftUrl(snapshot, requestType);
		}
		return super.buildURL(...arguments);
	}
}
