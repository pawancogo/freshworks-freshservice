import ApplicationSerializer from './application';
import { VISIBILITY_KEYS, FOLDER_FIELDS, FOLDER_VISIBILITY_FIELDS, ACL_KEYS } from 'freshservice/constants/solutions/folder';
import { inject as service } from '@ember/service';
import { get } from '@ember/object';
import { addAttributesToJson } from 'freshservice/utils/serializer-utils/serializer-util'
import { unescapeHtml } from 'freshservice/utils/common';

export default class Folder extends ApplicationSerializer {
	@service currentAccount;
	mapValueToKey(arr, key, value, fieldName = '') {
		arr.map(obj => {
			obj[key] = ['manage_by_group_ids', 'group_ids'].includes(fieldName) ? unescapeHtml(obj[value]) : obj[value];
			return obj;
		});
	}

	hanleApprovalSerializePayload(json, snapshot) {
		if (snapshot.record.hasApproval) {

			if (json.approval_settings) {
				json.approval_settings = {
					'approval_type': parseInt(json.approval_settings.approval_type),
					'approver_ids': json.approval_settings.approver_ids.map(agent => agent.user_id || agent.id)
				}
			}

		} else {
			// send empty hash if no approval config found
			json.approval_settings = {};
		}

		// delete this config if no approvals feature is found
		if (!get(this, 'currentAccount').hasFeature('solution_approvals')) {
			delete json.approval_settings;
		}
	}

	normalizeFindRecordResponse(store, primaryModelClass, payload/*, id, requestType*/) {
		FOLDER_FIELDS.forEach((key) => {
			if (key in payload.folder) {
				this.mapValueToKey(payload.folder[key], 'value', 'name', key);
			}
		});

		if (payload.folder.approval_settings) {
			this.mapValueToKey(payload.folder.approval_settings['approver_ids'], 'value', 'name');
		}
		else{
			payload.folder.approval_settings = {
				approver_ids : [],
				approval_type : undefined
			}
		}

		return super.normalizeFindRecordResponse(...arguments);
	}

	/*	remove manage_by_group_ids in query response as its response clashes with
			folders view response which contains groups with name
	*/
	normalizeQueryResponse(store, primaryModelClass, payload/*, id, requestType*/) {
		payload.folders.map(folder => {
			FOLDER_FIELDS.forEach(key => {
				delete folder[key];
			});
		});
		return super.normalizeQueryResponse(...arguments);
	}

	removeKeys(json) {
		if ('visibility' in json) {

			json.visibility = parseInt(json.visibility);

			let keys = VISIBILITY_KEYS[json.visibility];

			keys.forEach(key => {
				delete json[key];
			});
		}

		delete json.has_approval;
	}

	removeACLFields(json) {
		var updated_json = {};
		for(let k in json) {
			if(Object.prototype.hasOwnProperty.call(json, k)) {
				!ACL_KEYS.includes(k) && (updated_json[k] = json[k]);
			}
		}

		return updated_json;
	}

	serialize(snapshot, options) {
		let json = super.serialize(snapshot, options);

		if(snapshot.record.changedAttributes().parentId?.[1] === null){
			const forcedAttributes = ['visibility', 'workspaceIds', 'manageByGroupIds', 'requesterGroupIds', 'groupIds', 'departmentIds', 'approvalSettings'];
			json = addAttributesToJson({ json, snapshot, forcedAttributes });
		}
		
		this.hanleApprovalSerializePayload(json, snapshot);
		this.removeKeys(json);

		// add visiblity if there is a change in dependent field array
		FOLDER_VISIBILITY_FIELDS.forEach(field => {
			if (field in json) {
				json['visibility'] = parseInt(snapshot.record.visibility);
			}
		});	
		
		// send multi select fields values as an array
		FOLDER_FIELDS.forEach((key) => {
			if (key in json) {
				json[key] = json[key].map(value => parseInt(value.id));
			}
		});

		if (json.workspace_ids) {
			json.workspace_ids = json.workspace_ids.map(workspace => parseInt(workspace));
		}
		if(json.parent_id) {
			return this.removeACLFields(json);
		}

		return json;
	}
}
