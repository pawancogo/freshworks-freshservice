
import ApplicationSerializer from './application';

import { isPresent, isNone } from '@ember/utils';
import { inject as service } from '@ember/service';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';

import { isObjectEmpty } from 'freshservice/utils/common';

import { serializeAttachments } from 'freshservice/utils/serializer-utils/serialize-attachments';
import { FIELD_NAME_ALIAS } from 'freshservice/constants/tickets/associations';
import { serializeCustomFields } from 'freshservice/utils/serializer-utils/serialize-custom-fields';
export default class ReleaseSerializer extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {

	@service currentAccount;
	@service moment;

	attrs = {
		attachments : {
			serialize   : 'id',
			deserialize : 'records',
		},
		cloudAttachments: {
			serialize: 'records'
		},
		cloudFiles: {
			deserialize: 'records'
		},
		requester : {
			deserialize : 'records',
		},
		department : {
			deserialize : 'records',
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

		// If the serializeBelongsTo flag is not set in the adapter options, serialize additional attributes and relationships in the JSON payload.
		// Note: This step is necessary because the payload may have been serialized in the serializeBelongsTo function if the flag is set to true.
		if (!snapshot?.adapterOptions?.serializeBelongsTo) {
			record.responderId && (json[FIELD_NAME_ALIAS.agent] = +record.responderId);
			record.groupId && (json[FIELD_NAME_ALIAS.group] = +record.groupId);

			let departmentId = record.departmentId;
			if (departmentId) {
				// record.departmentId will be of type 'Object' when 'department_search' feature is enabled on current account as field tyoe will be autocomplete
				departmentId = isNaN(departmentId) ? departmentId.id : departmentId;
				departmentId && (json[FIELD_NAME_ALIAS.department] = +departmentId);
			}

			json = serializeAttachments(json);

			if (isPresent(json.custom_fields)) {
				json.custom_fields = serializeCustomFields(this.store, json.custom_fields, {
					module: 'release',
					removePrefix: true,
					momentService: this.moment,
					convertNumberToString: true,
					convertCheckboxToBoolean: !record.isNew,
					isEdit: !record.isNew
				});
			}

			if(this.currentAccount.isD42Enabled) {
				delete json.assets;
				delete json.associated_cis_and_services_ids;
			}
		} else {
			json = serializeAttachments(json);
		}

		return json;
	}

	// In release entity we are reading the agent and group details from the relationship. While updating the serializer is ignoring the updated relationship attributes, so the below `serializeBelongsTo` is overriding this to allow the updated relationship attributes while saving the release entity form for Workload management.
	serializeBelongsTo(snapshot, json, relationship) {
		if(snapshot?.adapterOptions?.serializeBelongsTo) {
			let key = relationship.key;
			let belongsToId = snapshot.belongsTo(key, { id: true });
			let payloadKey = this.keyForRelationship(key, 'belongsTo', 'serialize');
			json[payloadKey] = isNone(belongsToId) ? null : +belongsToId;
			if (!(json[payloadKey] in snapshot.changedAttributes()) && (payloadKey !== 'group_id' &&  payloadKey !== 'agent_id')) {
				delete json[payloadKey];
			}
		} else {
			super.serializeBelongsTo(...arguments);
		}
	}

	normalizeQueryResponse(store, modelClass, payload, id, requestType) {
		/**
		 * Setting `null` for associations explicitly here, since backend needed backward compatibility support
		 * for the existing `api/_/tickets` index endpoint (used by mkp.integrations also) - all modules have same view
		 * todo @midhun - to check if we can rectify this in BE itself since release list api might not have dependency for backward compatibility
		 */
		payload.releases.forEach(release => {
			const associations = ['agent', 'group', 'department', 'requester', 'attachments'];

			associations.forEach((_association) => {
				if (_association in release && isObjectEmpty(release[_association])) {
					release[_association] = null;
				}
			});

			// this is added where release form fields are not available, but the status value is consumed in UI via releases index api
			if(release?.status_name && (typeof release?.status_name === 'string')) {
				release.status_name_text = release.status_name;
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
		payload.meta && (payload.release.meta = payload.meta);

		return super.normalizeUpdateRecordResponse(store, primaryModelClass, payload, id, requestType);
	}
}
