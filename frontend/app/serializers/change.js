import ApplicationSerializer from './application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';
import { isPresent } from '@ember/utils';
import { inject as service } from '@ember/service';

import { FIELD_NAME_ALIAS } from 'freshservice/constants/tickets/associations';
import { serializeCustomFields } from 'freshservice/utils/serializer-utils/serialize-custom-fields';
import { excludeHiddenFields } from 'freshservice/utils/business-rule-executor';
import { handleAutoCompleteField } from 'freshservice/utils/model-serializer-util';
import { serializeAttachments } from 'freshservice/utils/serializer-utils/serialize-attachments';
import { serializePlanningFields } from 'freshservice/utils/serializer-utils/serialize-planning-fields';
import { isObjectEmpty } from 'freshservice/utils/common';
import { removeValueFromModelForRemovedChoicesFromDropdowns } from 'freshservice/utils/tcpr/common';

export default class ChangeSerializer extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {
	@service moment;
	@service currentAccount;

	attrs = {
		attachments: {
			serialize: 'id',
			deserialize: 'records'
		},
		requester : {
			deserialize : 'records',
		},
		maintenanceWindow : {
			serialize: false,
			deserialize : 'records',
		},
		department : {
			deserialize : 'records',
		},
		cloudAttachments: {
			serialize: 'records'
		},
		cloudFiles: {
			deserialize: 'records'
		},
		approvalStatus: {
			serialize: false,
		},
		requesterForHoverCard: {
			deserialize: 'records'
		},
		agent: {
			deserialize: 'records'
		},
		group: {
			deserialize: 'records'
		},
		release : {
			deserialize : 'records',
		}
	}

	serialize(snapshot) {
		let json = super.serialize(snapshot);
		let record = snapshot.record;

		!snapshot.isNew && removeValueFromModelForRemovedChoicesFromDropdowns(record, json);

		handleAutoCompleteField(json, 'requester_id', { alternativeKey: 'email' });
		record.responderId && (json[FIELD_NAME_ALIAS.agent] = +record.responderId); // `responderId` is aliased to `agentId` in `change` model
		record.groupId && (json[FIELD_NAME_ALIAS.group] = +record.groupId);

		record.br_validation_excludes && (json['br_validation_excludes'] = record.br_validation_excludes);

		let departmentId = record.departmentId;
		if (departmentId) {
			// record.departmentId will be of type 'Object' when 'department_search' feature is enabled on current account as field tyoe will be autocomplete
			departmentId = isNaN(departmentId) ? departmentId.id : departmentId;
			departmentId && (json[FIELD_NAME_ALIAS.department] = +departmentId);
		}

		// if attachment_ids is present in disabled fields we can remove it, as we have added serialize attachment ids, ids will
		// will be always sent to api. But if a br rule is present to disable attachments we should not send attachment_ids
		if(isPresent(record.br_validation_excludes_fields) && isPresent(record.br_validation_excludes_fields.disabled)) {
			record.br_validation_excludes_fields.disabled.forEach(field => {
				if((field in json) && field === 'attachment_ids') {
					delete json[field];
				}
			});
		}

		json = serializeAttachments(json);

		if (isPresent(json.custom_fields)) {
			json.custom_fields = serializeCustomFields(this.store, json.custom_fields, {
				module: 'change',
				removePrefix: true,
				momentService: this.moment,
				convertNumberToString: true,
				convertCheckboxToBoolean: !record.isNew,
				isEdit: !record.isNew
			});
		}

		json = excludeHiddenFields(json, record.br_hidden_fields, 'change');

		if (isPresent(json.planning_fields)) {
			const planningFields = serializePlanningFields(json.planning_fields);

			if (isObjectEmpty(planningFields)) {
				delete json.planning_fields;
			} else {
				json.planning_fields = planningFields;
			}
		}

		if (isPresent(json.category) || isPresent(json.sub_category) || isPresent(json.item_category)) {
			json.category = record.category;
			json.sub_category = record.subCategory;
			json.item_category = record.itemCategory;
		}

		// On applying template, if department is present in template, its value will be set in department_name in model to show department name in UI
		// But this attribute is not required for BE, hence removing it here
		if (isPresent(json.department_name)) {
			delete json.department_name;
		}

		if(this.currentAccount.isD42Enabled) {
			delete json.assets;
			delete json.associated_cis_and_services_ids;
        }

		return json;
	}

	normalizeQueryResponse(store, modelClass, payload, id, requestType) {
		/**
		 * Setting `null` for associations explicitly here, since backend needed backward compatibility support
		 * for the existing `api/_/tickets` index endpoint (used by mkp.integrations also) - all modules have same view
		 * todo @midhun - to check if we can rectify this in BE itself since change list api might not have dependency for backward compatibility
		 */
		payload.changes.forEach(change => {
			const associations = ['agent', 'group', 'department', 'requester', 'attachments', 'maintenance_window'];

			associations.forEach((_association) => {
				if (_association in change && isObjectEmpty(change[_association])) {
					change[_association] = null;
				}
			});

			// this is added where change form fields are not available, but the status value is consumed in UI via changes index api
			if(change?.status_name && (typeof change?.status_name === 'string')) {
				change.status_name_text = change.status_name;
			}
		});

		// Count call - wrapping `payload.count` inside `payload.meta`
		let { count } = payload;
		if (isPresent(count)) {
			payload.meta = { count: payload.count };
			delete payload.count;
		}

		return super.normalizeQueryResponse(store, modelClass, payload, id, requestType);
	}

	normalizeFindRecordResponse(store, primaryModelClass, payload, id, requestType) {
		let change = payload.change;
		// this is added where release form fields are not available, but the status value is consumed in UI via changes.release index api
		if(change?.release?.status_name && (typeof change?.release?.status_name === 'string')) {
			change.release.status_name_text = change.release.status_name;
		}

		return super.normalizeFindRecordResponse(store, primaryModelClass, payload, id, requestType);
	}

	normalizeUpdateRecordResponse (store, primaryModelClass, payload, id, requestType) {
		/*
			Ticket Serializer - reference
			Used for scopedPrivileges changes on property form,
			checked ember-resource-metadata package, on how resource level meta are set,
			due to time constraints, setting meta to change model itself, this is a hacky way, will revisit soon
		*/
		if(payload.meta) {
			payload.change.meta = payload.meta;
		}
		return super.normalizeUpdateRecordResponse(store, primaryModelClass, payload, id, requestType);
	}

}
