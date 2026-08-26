import ApplicationSerializer from 'freshservice/serializers/application';

import { isArray } from '@ember/array';
import { inject as service } from '@ember/service';

import { EMPLOYEE_JOURNEY_MODULES, MODULE_VIEW_VISIBILITY } from 'freshservice/constants/module-view';
import { getCustomLookupUnassigned } from 'freshservice/constants/filter-fields-options';

import { modifyOutgoingPayload, modifyOutgoingAdvancedQueryHashPayload, getViewPayload, viewHashGenerator, getCustomDateFields } from 'freshservice/utils/module-view';
import { jsonStringify } from 'freshservice/utils/common';

import FieldUtils from 'freshservice/utils/field-utils';
import { updateQueryParams } from 'freshservice/utils/module-view';
import { underscore } from '@ember/string';
export default class TCPRFilterSerializer extends ApplicationSerializer {
	@service intl;
	@service moment;
	@service moduleFields;
	@service currentUser;
	@service currentAccount;
	@service router;

	module = '';
	hasAdvancedFiltersFeature = false;

	_transformQueryHash(filter) {
		if(filter.query_hash || filter.advanced_query_hash) {
			let customLookupUnassigned = getCustomLookupUnassigned(this.intl);
			const hasAdvancedQueryHash = (this.hasAdvancedFiltersFeature && filter.advanced_query_hash);
			FieldUtils.processTPCRFilterPayload(filter, customLookupUnassigned, hasAdvancedQueryHash, this.currentUser, this.intl, this.moment, this.module);
		}
	}

	_handleRecord(payload) {
		const moduleFilterName = `${underscore(this.module)}_filter`; // Ex: problem_filter
		const queryHash = payload[moduleFilterName].query_hash;
		const advancedQueryHash = payload[moduleFilterName].advanced_query_hash;

		if (queryHash || advancedQueryHash) {
			this._transformQueryHash(payload[moduleFilterName]);
		}

		if (this.moduleService.legacyHasUnSavedFilter) {
			let legacyHasUnSavedFilter = payload?.meta?.unsaved_filter;

			if (legacyHasUnSavedFilter) {
				this._transformQueryHash(legacyHasUnSavedFilter);
				legacyHasUnSavedFilter.query_hash = jsonStringify(legacyHasUnSavedFilter.query_hash);
				updateQueryParams(this.moduleService, 'viewQueryHash', 'pageParamsPref', legacyHasUnSavedFilter);
			} else {
				this.moduleService.legacyHasUnSavedFilter = false;
			}
		}
	}

	_handleRecordPermission(payload) {
		let userId = payload[`${underscore(this.module)}_filter`].user_id;
		let groupId = payload[`${underscore(this.module)}_filter`].group_id;
		let visibility = payload[`${underscore(this.module)}_filter`].visibility;

		const hasAccess = +userId === this.currentUser.userId && +visibility === MODULE_VIEW_VISIBILITY.ONLY_ME;
		const allAgentsAccess = +visibility === MODULE_VIEW_VISIBILITY.ALL_AGENTS;
		const groupAccess = groupId === null || (this.module === 'alert' && groupId === undefined) || this.currentUser?.groups.includes(+groupId);

		payload[`${underscore(this.module)}_filter`].editable = hasAccess || allAgentsAccess || groupAccess;
	}

	//it will check whether the filter should be editable or not based on the "editable_filter_ids" provided in the meta object.
	_handleQuery(payload) {
		payload[`${underscore(this.module)}_filters`].forEach(filter => {
			filter.editable = payload.meta.editable_filter_ids.includes(filter.id);
		});
	}

	// remove 'any' choice from query hash
	_handleSerialize(json) {
		if(json.query_hash) {
			//remove the prefix 'cf_' from the custom field name 'cf_cname' and trim it down to 'cname'.
			const customDateFields = getCustomDateFields(this.moduleFields[`${this.module}FormFieldNames`]).map(f => f.slice(3));
			const dateFields = ['created_at', 'planned_start_date', 'planned_end_date', ...customDateFields];

			if (json.query_hash.length === 1 && dateFields.includes(json.query_hash[0].condition) && json.query_hash[0].value === '-1') {
				json.query_hash = [];
			} else {
				json.query_hash = json.query_hash.filter(query => {
					if (!dateFields.includes(query.condition) || (dateFields.includes(query.condition) && query.value !== '-1')) return query;
				});
			}
		}
	}

	normalizeQueryResponse(store, primaryModelClass, payload, id, requestType) {
		this._handleQuery(payload);

		return super.normalizeQueryResponse(store, primaryModelClass, payload, id, requestType);
	}

	normalizeCreateRecordResponse(store, primaryModelClass, payload, id, requestType) {
		this._handleRecordPermission(payload);

		return super.normalizeCreateRecordResponse(store, primaryModelClass, payload, id, requestType);
	}

	normalizeUpdateRecordResponse(store, primaryModelClass, payload, id, requestType) {
		this._handleRecord(payload);
		this._handleRecordPermission(payload);

		return super.normalizeUpdateRecordResponse(store, primaryModelClass, payload, id, requestType);
	}

	normalizeFindRecordResponse(store, primaryModelClass, payload, id, requestType) {
		this._handleRecord(payload);

		return super.normalizeFindRecordResponse(store, primaryModelClass, payload, id, requestType);
	}

	serialize(snapshot, options) {
		let json = super.serialize(snapshot, options);

		let record = snapshot.record;

		// create filter record
		if (snapshot?.adapterOptions?.create) {

			if (+json.visibility === MODULE_VIEW_VISIBILITY.GROUP_AGENTS && ('group_id' in json)) {
				json.group_id = +json.group_id;
			} else {
				delete json.group_id;
			}

			json.visibility = +json.visibility;

			if (json.query_hash) {
				json.query_hash = FieldUtils.handlePrefixPostProcessing(json.query_hash, false);
				modifyOutgoingPayload(json.query_hash, this.currentAccount, this.module);
			} else if(json.advanced_query_hash) {
				['all', 'any'].forEach(key => {
					if (json.advanced_query_hash[key]) {
						const queryHash = json.advanced_query_hash[key];
						// Replace the original array with the updated one
						json.advanced_query_hash[key] = FieldUtils.handlePrefixPostProcessing(queryHash, false);
					}
				});

				modifyOutgoingAdvancedQueryHashPayload(json.advanced_query_hash, this.currentAccount, this.module);
			}

		} else {
			let queryHash;
			let advancedQueryHash = null;
			let modelParams = snapshot?.adapterOptions?.modelParams;

			if(this.hasAdvancedFiltersFeature && 
				(
					modelParams.advanced_query_hash || 
					(!(modelParams.query_hash) && record.advancedQueryHash)
				)
			) {
				advancedQueryHash = {};
				['all', 'any'].forEach(key => {
					if (record.advancedQueryHash[key]) {
						const queryHash = record.advancedQueryHash[key];
						// Replace the original array with the updated one
						advancedQueryHash[key] = FieldUtils.handlePrefixPostProcessing(queryHash, false);
					}
				});
				modifyOutgoingAdvancedQueryHashPayload(advancedQueryHash, this.currentAccount, this.module);
				queryHash = null;
			} else {
				queryHash = isArray(record.queryHash) ? record.queryHash : viewHashGenerator(record.queryHash, this.module);
				queryHash = FieldUtils.handlePrefixPostProcessing(queryHash, false);
				modifyOutgoingPayload(queryHash, this.currentAccount, this.module);
			}

			// API requires to send all properties for ticket view update instead of changedAttributes
			json = getViewPayload(json, record, modelParams, queryHash, this.hasAdvancedFiltersFeature, advancedQueryHash);
		}

		this._handleSerialize(json);

		// convert UTC to API format - to be removed after API changes to UTC
		if ('query_hash' in json && Array.isArray(json.query_hash)) {

			json.query_hash.forEach(query => {
				const { condition, value } = query;
				const isDateCondition = ['created_at', 'planned_start_date', 'planned_end_date'].includes(condition);
				const formatDate = (val) => this.moment.moment(val).locale('en').format();

				if (isDateCondition && value?.from && value?.to) {
					query.value.from = formatDate(value.from);
					query.value.to = formatDate(value.to);
				}
			});
		}

		// if below values are not preset in json, populate it from record
		// handle redirection cases from dashboard and requester page
		if (!('order_by' in json) && !('order_type' in json)) {
			json.order_by = record.orderBy;
			json.order_type = record.orderType;
		}

		return json;
	}
}
