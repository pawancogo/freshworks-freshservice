import ApplicationSerializer from './application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';
import { isPresent } from '@ember/utils';
import { inject as service } from '@ember/service';

import { isObjectEmpty } from 'freshservice/utils/common';
import { serializeAttachments } from 'freshservice/utils/serializer-utils/serialize-attachments';
import { FIELD_NAME_ALIAS } from 'freshservice/constants/tickets/associations';
import { serializeCustomFields } from 'freshservice/utils/serializer-utils/serialize-custom-fields';
import { handleAutoCompleteField } from 'freshservice/utils/model-serializer-util';
import { excludeHiddenFields } from 'freshservice/utils/business-rule-executor';

export default class ProblemSerializer extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {
	@service moment;
	@service currentUser;
	@service currentAccount;

	attrs = {
		attachments : {
			serialize   : 'id',
			deserialize : 'records',
		},
		articles: {
			deserialize: 'records'
		},
		requester : {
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
		requesterForHoverCard: {
			deserialize: 'records'
		},
		agent: {
			deserialize: 'records'
		},
		group: {
			deserialize: 'records'
		}
	};

	serialize(snapshot) {
		let json = super.serialize(snapshot);
		let record = snapshot.record;

		handleAutoCompleteField(json, 'requester_id', { alternativeKey: 'email' });

		record.responderId && (json[FIELD_NAME_ALIAS.agent] = +record.responderId); // `responderId` is aliased to `agentId` in `problem` model
		record.groupId && (json[FIELD_NAME_ALIAS.group] = +record.groupId);

		record.br_validation_excludes && (json['br_validation_excludes'] = record.br_validation_excludes);

		let departmentId = record.departmentId;
		if (departmentId) {
			// record.departmentId will be of type 'Object' when 'department_search' feature is enabled on current account as field tyoe will be autocomplete
			departmentId = isNaN(departmentId) ? departmentId.id : departmentId;
			departmentId && (json[FIELD_NAME_ALIAS.department] = +departmentId);
		}

		json = serializeAttachments(json);

		if (isPresent(json.custom_fields)) {
			json.custom_fields = serializeCustomFields(this.store, json.custom_fields, {
				module: 'problem',
				removePrefix: true,
				momentService: this.moment,
				convertNumberToString: true,
				convertCheckboxToBoolean: !record.isNew,
				isEdit: !record.isNew
			});
		}

		json = excludeHiddenFields(json, record.br_hidden_fields, 'problem');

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
		 * todo @midhun - to check if we can rectify this in BE itself since problem list api might not have dependency for backward compatibility
		 */
		payload.problems.forEach(problem => {
			const associations = ['agent', 'group', 'department', 'requester', 'attachments'];

			associations.forEach((_association) => {
				if (_association in problem && isObjectEmpty(problem[_association])) {
					problem[_association] = null;
				}
			});

			// this is added where problem form fields are not available, but the status value is consumed in UI via problems index api
			if(problem?.status_name && (typeof problem?.status_name === 'string')) {
				problem.status_name_text = problem.status_name;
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

	normalizeUpdateRecordResponse (store, primaryModelClass, payload, id, requestType) {
		// Used for scopedPrivileges changes on property form
		payload.meta && (payload.problem.meta = payload.meta);

		return super.normalizeUpdateRecordResponse(store, primaryModelClass, payload, id, requestType);
	}
}
