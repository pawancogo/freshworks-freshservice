import ApplicationSerializer from './application';

import { isArray } from '@ember/array';
import { inject as service } from '@ember/service';

import { MODULE_VIEW_VISIBILITY } from 'freshservice/constants/module-view';
import { MODULE_CONFIG } from "freshservice/constants/tickets/module-config";
import { getCustomLookupUnassigned } from 'freshservice/constants/filter-fields-options';

import { modifyOutgoingPayload,
	modifyOutgoingAdvancedQueryHashPayload,
	getViewPayload,
	viewHashGenerator,
	getCustomDateFields,
	normalizeWorkspaceQueryHash
} from 'freshservice/utils/module-view';

import FieldUtils from 'freshservice/utils/field-utils';

export default class TicketFilterSerializer extends ApplicationSerializer {
	@service intl;
	@service moment;
	@service moduleFields;
	@service currentUser;
	@service currentAccount;

	handleRecord(payload) {
		if(payload.ticket_filter?.query_hash || payload.ticket_filter?.advanced_query_hash) {
			let customLookupUnassigned = getCustomLookupUnassigned(this.intl);
			const hasAdvancedQueryHash = (payload.ticket_filter.advanced_query_hash);
			FieldUtils.processTPCRFilterPayload(payload.ticket_filter, customLookupUnassigned, hasAdvancedQueryHash, this.currentUser, this.intl, this.moment, 'ticket', this.currentAccount);
			normalizeWorkspaceQueryHash(payload.ticket_filter, this.currentAccount, MODULE_CONFIG.module);
		}
	}

	handleRecordPermission(payload) {
		let userId = payload.ticket_filter.user_id;
		let groupId = payload.ticket_filter.group_id;
		let visibility = payload.ticket_filter.visibility;

		let hasAccess = +userId === this.currentUser.userId && +visibility === MODULE_VIEW_VISIBILITY.ONLY_ME;
		let allAgentsAccess = +visibility === MODULE_VIEW_VISIBILITY.ALL_AGENTS;
		let groupAccess = groupId === null || this.currentUser?.groups.includes(+groupId);

		payload.ticket_filter.editable = hasAccess || allAgentsAccess || groupAccess;
	}

	handleQuery(payload) {
		payload.ticket_filters.forEach(filter => {
			filter.editable = payload.meta.editable_filter_ids.includes(filter.id);
		});
	}

	handleSerialize(json) {
		if(json.query_hash) {
			// remove 'any' from queryhash
			let customDateFields = getCustomDateFields(this.moduleFields[`${MODULE_CONFIG.module}FormFieldNames`]).map(f => f.slice(3)),
				dateFields = ['created_at', 'planned_start_date', 'planned_end_date', ...customDateFields];
			if(json.query_hash.length === 1 && dateFields.includes(json.query_hash[0].condition) && json.query_hash[0].value === '-1') {
				json.query_hash = [];
			} else {
				json.query_hash = json.query_hash.filter(query => {
					if(!dateFields.includes(query.condition) || (dateFields.includes(query.condition) && query.value !== '-1')) return query;
				});
			}
		}
	}

	normalizeQueryResponse(store, primaryModelClass, payload, id, requestType) {
		this.handleQuery(payload);
		if(payload.ticket_filters) {
			payload.ticket_filters.forEach(filter => {
				normalizeWorkspaceQueryHash(filter, this.currentAccount, MODULE_CONFIG.module);
			});
		}
		return super.normalizeQueryResponse(store, primaryModelClass, payload, id, requestType);
	}

	normalizeCreateRecordResponse(store, primaryModelClass, payload, id, requestType) {
		this.handleRecordPermission(payload);
		if (payload.ticket_filter?.query_hash || payload.ticket_filter?.advanced_query_hash) {
			normalizeWorkspaceQueryHash(payload.ticket_filter, this.currentAccount, MODULE_CONFIG.module);
		}
		return super.normalizeCreateRecordResponse(store, primaryModelClass, payload, id, requestType);
	}

	normalizeUpdateRecordResponse(store, primaryModelClass, payload, id, requestType) {
		this.handleRecord(payload);
		this.handleRecordPermission(payload);
		return super.normalizeUpdateRecordResponse(store, primaryModelClass, payload, id, requestType);
	}

	normalizeFindRecordResponse(store, primaryModelClass, payload, id, requestType) {
		this.handleRecord(payload);
		return super.normalizeFindRecordResponse(store, primaryModelClass, payload, id, requestType);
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

			if(json.query_hash) {
				json.query_hash = FieldUtils.handlePrefixPostProcessing(json.query_hash, false);
				modifyOutgoingPayload(json.query_hash, this.currentAccount, MODULE_CONFIG.module);
			} else if(json.advanced_query_hash) {
				['all', 'any'].forEach(key => {
					if (json.advanced_query_hash[key]) {
						const queryHash = json.advanced_query_hash[key];
						// Replace the original array with the updated one
						json.advanced_query_hash[key] = FieldUtils.handlePrefixPostProcessing(queryHash, false);
					}
				});

				modifyOutgoingAdvancedQueryHashPayload(json.advanced_query_hash, this.currentAccount, MODULE_CONFIG.module);
			}

		} else {
			let queryHash;
			let advancedQueryHash = null;
			let modelParams = snapshot?.adapterOptions?.modelParams;

			if(modelParams.advanced_query_hash || !(modelParams.query_hash) && record.advancedQueryHash
			) {
				advancedQueryHash = {};
				['all', 'any'].forEach(key => {
					if (record.advancedQueryHash[key]) {
						const queryHash = record.advancedQueryHash[key];
						// Replace the original array with the updated one
						advancedQueryHash[key] = FieldUtils.handlePrefixPostProcessing(queryHash, false);
					}
				});
				modifyOutgoingAdvancedQueryHashPayload(advancedQueryHash, this.currentAccount, MODULE_CONFIG.module);
				queryHash = null;
			} else {
				queryHash = isArray(record.queryHash) ? record.queryHash : viewHashGenerator(record.queryHash, MODULE_CONFIG.module, null, this.currentAccount);
				queryHash = FieldUtils.handlePrefixPostProcessing(queryHash, false);
				modifyOutgoingPayload(queryHash, this.currentAccount, MODULE_CONFIG.module);
			}

			// API requires to send all properties for ticket view update instead of changedAttributes
			json = getViewPayload(json, record, modelParams, queryHash, true, advancedQueryHash);
		}

		this.handleSerialize(json);

		// convert UTC to API format - to be removed after API changes to UTC
		if('query_hash' in json && Array.isArray(json.query_hash)) {
			json.query_hash.forEach(query => {
				if((query.condition === 'created_at' || query.condition === 'planned_start_date' || query.condition === 'planned_end_date') && query.value?.from && query.value?.to) {
					query.value.from = this.moment.moment(query.value.from).locale('en').format();
					query.value.to = this.moment.moment(query.value.to).locale('en').format();
				}
			});
		}

		// if below values are not preset in json, populate it from record
		// handle redirection cases from dashboard and requester page
		if(!('order_by' in json) && !('order_type' in json)) {
			json.order_by = record.orderBy;
			json.order_type = record.orderType;
		}

		return json;
	}
}
