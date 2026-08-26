import ApplicationSerializer from './application';

import { isArray } from '@ember/array';
import { inject as service } from '@ember/service';

import { modifyOutgoingPayload, viewHashGenerator, getCustomDateFields, normalizeWorkspaceQueryHash } from 'freshservice/utils/module-view';
import { MODULE_VIEW_VISIBILITY } from 'freshservice/constants/module-view';
import { MODULE_CONFIG } from 'freshservice/constants/board/module-config';
import { getCustomLookupUnassigned } from 'freshservice/constants/filter-fields-options';

import FieldUtils from 'freshservice/utils/field-utils';
import { WORKSPACE_PRIMARY_FILTER, WORKSPACE_GLOBAL_FILTER } from 'freshservice/constants/common/form-field-configs/default';

export default class BoardSerializer extends ApplicationSerializer {
	@service intl;
	@service moment;
	@service currentAccount;
	@service moduleFields;
	@service currentUser;

	handlePayload(payload) {
		if(payload.board.query_hash) {
			let customLookupUnassigned = getCustomLookupUnassigned(this.intl);
			FieldUtils.processTPCRFilterPayload(payload.board, customLookupUnassigned, false, this.currentUser, this.intl, this.moment, MODULE_CONFIG.module, this.currentAccount);
			normalizeWorkspaceQueryHash(payload.board, this.currentAccount, MODULE_CONFIG.module);
		}

		if(payload.board.meta){
			payload.board.column_mappings = payload.board.meta.column_mappings // since ember-data does not support meta on findRecord
		}
	}

	normalizeUpdateRecordResponse (store, primaryModelClass, payload, id, requestType) {
		this.handlePayload(payload);
		return super.normalizeUpdateRecordResponse(store, primaryModelClass, payload, id, requestType);
	}

	normalizeFindRecordResponse(store, primaryModelClass, payload, id, requestType) {
		this.handlePayload(payload);

		return super.normalizeFindRecordResponse(store, primaryModelClass, payload, id, requestType);
	}

	normalizeQueryResponse(store, primaryModelClass, payload, id, requestType) {
		if(payload.boards) {
			payload.boards.forEach(board => {
				normalizeWorkspaceQueryHash(board, this.currentAccount, MODULE_CONFIG.module);
			});
		}
		return super.normalizeQueryResponse(store, primaryModelClass, payload, id, requestType);
	}

	normalizeCreateRecordResponse(store, primaryModelClass, payload, id, requestType) {
		this.handlePayload(payload);
		if (payload.board && payload.board.query_hash) {
			normalizeWorkspaceQueryHash(payload.board, this.currentAccount, MODULE_CONFIG.module);
		}
		return super.normalizeCreateRecordResponse(store, primaryModelClass, payload, id, requestType);
	}

	handleAny(json) {
		// remove 'any' from queryhash, BE doesn't have any such filter
		let customDateFields = getCustomDateFields(this.moduleFields[`${MODULE_CONFIG.module}FormFieldNames`]).map(f => f.slice(3)),
			dateFields = ['created_at', 'planned_start_date', 'planned_end_date', ...customDateFields];
		if(json.query_hash.length === 1 && dateFields.includes(json.query_hash[0].condition) && json.query_hash[0].value === '-1') {
			json.query_hash = [];
		} else {
			json.query_hash = json.query_hash.filter(query => {
				if ((query.condition !== 'created_at' && !customDateFields.includes(query.condition))
					|| ((query.condition === 'created_at' || customDateFields.includes(query.condition)) && query.value !== '-1')) return query;
			});
		}
	}

	setWorkspaceInQueryHash(queryHash) {
		if(this.currentAccount.isMultiWorkspaceMode){
			queryHash.push(WORKSPACE_GLOBAL_FILTER);
		}
		else if(this.currentAccount.isSingleWsMode){
			queryHash.push(WORKSPACE_PRIMARY_FILTER);
		}
	}

	serialize(snapshot, options) {
		let json = super.serialize(snapshot, options);
		let record = snapshot.record;

		if(snapshot?.adapterOptions?.createNew) { //Both new board and saveAs board comes here
			if(json.query_hash) {//saveAs
				// remove cf_ before saving
				json.query_hash = FieldUtils.handlePrefixPostProcessing(json.query_hash, false);
				modifyOutgoingPayload(json.query_hash, this.currentAccount, MODULE_CONFIG.module);
				this.handleAny(json);
			} else {//new board
				//for phase 1 these are not accepted by BE (default = {column_type => status, module_type => Ticket(TPCR)})
				delete json.column_type;
				delete json.module_type;
				json.query_hash = [{value: "six_months", condition: "created_at", operator: "is_greater_than", type: "default"}]; //defaulting filter for a completely new board
				this.setWorkspaceInQueryHash(json.query_hash);
			}

			if(snapshot.adapterOptions.saveAsBoardId) {
				json.parent_id = +snapshot.adapterOptions.saveAsBoardId;//this copies the custom sort orders from the prev board
			}

			if(!json?.visibility) {//new board case when user doesnt have manager user perm. setting default value
				json.visibility = +record.visibility;
			}
		} else if(snapshot?.adapterOptions?.queryHashUpdate) {
			let queryHash = isArray(record.queryHash) ? record.queryHash : viewHashGenerator(record.queryHash, MODULE_CONFIG.module, null, this.currentAccount);
			// remove cf_ before saving
			json.query_hash = FieldUtils.handlePrefixPostProcessing(queryHash, false);
			modifyOutgoingPayload(json.query_hash, this.currentAccount, MODULE_CONFIG.module);
			this.handleAny(json);
		} else if(snapshot?.adapterOptions?.colLimitOrPosUpdate && json?.query_hash) {
			delete json.query_hash;
		}//else will be Update of name or visibility alone

		if(json?.visibility) {
			json.visibility = +record.visibility;
		}

		if(record.visibility == MODULE_VIEW_VISIBILITY.GROUP_AGENTS && ('group_id' in json)) {
			json.group_id = +json.group_id;
			json.visibility = +record.visibility;//cases where only group is changed
		} else {
			delete json.group_id;
		}

		if(snapshot?.adapterOptions?.removeCustomSort) {
			json = {
				custom_sort: false
			}
		} else if(json.custom_sort) {
			delete json.custom_sort;//custom sort bool to be sent only when its false
		}

		if(Object.keys(json).length === 0) {//keyboard 'enter' save of form with no change case
			json.name = record?.name;
		}

		// convert UTC to API format - to be removed after API changes to UTC
		if('query_hash' in json && Array.isArray(json.query_hash)) {
			json.query_hash.forEach(query => {
				if((query.condition === 'created_at' || query.condition === 'planned_start_date' || query.condition === 'planned_end_date') && query.value?.from && query.value?.to) {
					query.value.from = this.moment.moment(query.value.from).locale('en').format();
					query.value.to = this.moment.moment(query.value.to).locale('en').format();
				}
			});
		}

		return json;
	}
}
