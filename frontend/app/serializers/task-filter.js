import ApplicationSerializer from './application';
import { isArray } from '@ember/array';
import { inject as service } from '@ember/service';

import { MODULE_VIEW_VISIBILITY } from 'freshservice/constants/module-view';
import MODULE_CONFIG from "freshservice/constants/tasks/module-config";

import { modifyOutgoingPayload, getViewPayload, viewHashGenerator } from 'freshservice/utils/module-view';

export default class TaskFilterSerializer extends ApplicationSerializer {
	@service currentUser;
	@service currentAccount;


	handleRecord(payload) {
		if(payload.task_filter.query_hash) {
			// populate data from meta into queryHash
			payload.task_filter.query_hash.forEach((query) => {
				if(payload.task_filter.meta && query.condition in payload.task_filter.meta) {
					query.value = payload.task_filter.meta[query.condition];
				}

				// convert API format to UTC
				if (['created_at', 'due_date', 'planned_start_date', 'planned_end_date'].includes(query.condition) && query.value?.from && query.value?.to) {
					query.value.from = this.moment.moment(query.value.from).locale('en').toISOString();
					query.value.to = this.moment.moment(query.value.to).locale('en').toISOString();
				}
			});
		}
	}
	handleRecordPermisson(payload) {
		let userId = payload.task_filter.user_id;
		let groupId = payload.task_filter.group_id;
		let visibility = payload.task_filter.visibility;

		let hasAccess = +userId === this.currentUser.userId && +visibility === MODULE_VIEW_VISIBILITY.ONLY_ME;
		let allAgentsAccess = +visibility === MODULE_VIEW_VISIBILITY.ALL_AGENTS;
		let groupAccess = groupId === null || this.currentUser?.groups.includes(+groupId);

		payload.task_filter.editable = hasAccess || allAgentsAccess || groupAccess;
	}

	handleQuery(payload) {
		payload.task_filters.forEach(filter => {
			filter.editable = payload.meta.editable_filter_ids.includes(filter.id);
		});
	}

	normalizeCreateRecordResponse(store, primaryModelClass, payload, id, requestType) {
		this.handleRecordPermisson(payload);
		return super.normalizeCreateRecordResponse(store, primaryModelClass, payload, id, requestType);
	}

	normalizeUpdateRecordResponse(store, primaryModelClass, payload, id, requestType) {
		this.handleRecord(payload);
		this.handleRecordPermisson(payload);
		return super.normalizeUpdateRecordResponse(store, primaryModelClass, payload, id, requestType);
	}

	normalizeQueryResponse(store, primaryModelClass, payload, id, requestType) {
		this.handleQuery(payload);
		return super.normalizeQueryResponse(store, primaryModelClass, payload, id, requestType);
	}


	normalizeFindRecordResponse(store, primaryModelClass, payload, id, requestType) {
		this.handleRecord(payload);
		return super.normalizeFindRecordResponse(store, primaryModelClass, payload, id, requestType);
	}

	handleSerialize(json) {
		// remove 'any' from queryhash
		// custom fields --> 'any' won't be passed in queryHash so we don't need to handle
		let dateFields = ['created_at', 'due_date', 'planned_start_date', 'planned_end_date'];

		//need to do cleanup on this
		if(json.query_hash.length === 1 && dateFields.includes(json.query_hash[0].condition) && json.query_hash[0].value === '-1') {
			json.query_hash = [];
		} else {
			json.query_hash = json.query_hash.filter(query => {
				if(!dateFields.includes(query.condition) || (dateFields.includes(query.condition) && query.value !== '-1')) return query;
			});
		}
	}

	serialize(snapshot, options) {
		let json = super.serialize(snapshot, options);

		let record = snapshot.record;

		if(snapshot?.adapterOptions?.create) {

			if(+json.visibility === MODULE_VIEW_VISIBILITY.GROUP_AGENTS && ('group_id' in json)) {
				json.group_id = +json.group_id;
			} else {
				delete json.group_id;
			}

			json.visibility = +json.visibility;

			modifyOutgoingPayload(json.query_hash, this.currentAccount, MODULE_CONFIG.module);
		} else {
			let queryHash = isArray(record.queryHash) ? record.queryHash : viewHashGenerator(record.queryHash, MODULE_CONFIG.module, null, this.currentAccount);

			modifyOutgoingPayload(queryHash, this.currentAccount, MODULE_CONFIG.module);
			json = getViewPayload(json, record, snapshot?.adapterOptions?.modelParams, queryHash);
			json.workspace_id = +json.workspace_id;
		}

		this.handleSerialize(json);

		// convert UTC to API format
		if('query_hash' in json && Array.isArray(json.query_hash)) {
			json.query_hash.forEach(query => {
				if((query.condition === 'created_at' || query.condition === 'due_date' || query.condition === 'planned_start_date' || query.condition === 'planned_end_date') && query.value?.from && query.value?.to) {
					query.value.from = this.moment.moment(query.value.from).locale('en').format();
					query.value.to = this.moment.moment(query.value.to).locale('en').format();
				}
			});
		}

		if(!('order_by' in json) && !('order_type' in json)) {
			json.order_by = record.orderBy;
			json.order_type = record.orderType;
		}
		return json;
	}
}
