import ApplicationSerializer from './application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';
import { isPresent, isEmpty } from '@ember/utils';
import { inject as service } from '@ember/service';

import { isObjectEmpty } from 'freshservice/utils/common';
import { serializeCustomFields } from 'freshservice/utils/serializer-utils/serialize-custom-fields';
import { serializeAttachments } from 'freshservice/utils/serializer-utils/serialize-attachments';
import { excludeHiddenFields } from 'freshservice/utils/business-rule-executor';
import { handleAutoCompleteField } from 'freshservice/utils/model-serializer-util';
import { deepCloneNestedObject } from 'freshservice/utils/common';

import {  getFieldNameAlias } from 'freshservice/constants/module-view';

export default class TicketSerializer extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {
	@service moment;
	@service currentAccount;

	attrs = {
		requester: {
			// serialize: 'id',
			deserialize: 'records'
		},
		requestedFor: {
			// serialize: 'id',
			deserialize: 'records'
		},
		responder: {
			// serialize: 'id',
			deserialize: 'records'
		},
		department: {
			// serialize: 'id',
			deserialize: 'records'
		},
		group: {
			// serialize: 'id',
			deserialize: 'records'
		},
		attachments: {
			serialize: 'id',
			deserialize: 'records'
		},
		cloudFiles: {
			// serialize: 'id',
			deserialize: 'records'
		},
		approvalStatus: {
			serialize: false
		},
		cloudAttachments: {
			serialize: 'records'
		},
		ticketLang: {
			serialize: false
		},
		ticketLangChange: {
			key: 'ticket_lang_change',
			serialize: false
		},
		ticketUserPreferences: {
			key: 'ticket_user_preferences',
			serialize: false
		}
	};

	normalizeQueryResponse(store, modelClass, payload, id, requestType) {
		/**
		 * Setting `null` for associations explicitly here, since backend needed backward compatibility support
		 * for the existing `api/_/tickets` index endpoint (used by mkp.integrations also)
		 */
		payload.tickets?.forEach(ticket => {
			const associations = ["responder", "group", "department", "requester", "attachments"];

			associations.forEach((_association) => {
				if (_association in ticket && isObjectEmpty(ticket[_association])) {
					ticket[_association] = null;
				}
			});

			// this is added where ticket form fields are not available, but the status value is consumed in UI via tickets index api
			if(ticket?.status_name && (typeof ticket?.status_name === 'string')) {
				ticket.status_name_text = ticket.status_name;
			}
			// this is added where ticket form fields are not available, but the priority value is consumed in UI via tickets index api
			if(ticket?.priority_name && (typeof ticket?.priority_name === 'string')) {
				ticket.priority_name_text = ticket.priority_name;
			}

			ticket.is_editable = payload.meta?.editable_ids?.includes(ticket.id);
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
		/*
			Used for scopedPrivileges changes on property form,
			checked ember-resource-metadata package, on how resource level meta are set,
			due to time constraints, setting meta to ticket model itself, this is a hacky way, will revisit soon
		*/
		if(payload.meta) {
			payload.ticket.meta = payload.meta;
		}
		return super.normalizeUpdateRecordResponse(store, primaryModelClass, payload, id, requestType);
	}

	serialize(snapshot, options) {
		let json = super.serialize(snapshot, options);
		let record = snapshot.record;
		let adapterOptions = snapshot?.adapterOptions;
		let TICKET_FIELD_NAME_ALIAS = getFieldNameAlias();

		// remove duplicate emails if present in cc email attribute
		// TODO: Handle at addon level, by not showing in search result if email already exists
		if('cc_emails' in json) {
			if(json?.cc_emails?.length) {
				json.cc_emails = [...new Set(json.cc_emails.map((email = '') => {
					let extractedValue = email.trim().match('<(.*)>');
					return isEmpty(extractedValue) ? email : extractedValue[1];
				}))];
			} else {
				delete json.cc_emails;
			}
		}

		record.groupId && (json[TICKET_FIELD_NAME_ALIAS.group] = +record.groupId);
		record.responderId && (json[TICKET_FIELD_NAME_ALIAS.agent] = +record.responderId);

		// to replace existing key with another key
		handleAutoCompleteField(json, 'requester_id', { alternativeKey: 'email' });
		handleAutoCompleteField(json, 'requested_for_id', { alternativeKey: 'requested_for_email' });

		let departmentId = record.departmentId;
		if (departmentId) {
			// record.departmentId will be of type 'Object' when 'department_search' feature is enabled on current account as field tyoe will be autocomplete
			departmentId = isNaN(departmentId) ? departmentId.id : departmentId;
			departmentId && (json[TICKET_FIELD_NAME_ALIAS.department] = +departmentId);
		}

		record.br_validation_excludes && (json['br_validation_excludes'] = record.br_validation_excludes);

		if (isEmpty(json.saved_reply_bcc)) {
			delete json.saved_reply_bcc;
		}

		if (isEmpty(json.saved_reply_cc)) {
			delete json.saved_reply_cc;
		}

		if (isEmpty(json.saved_forward_cc)) {
			delete json.saved_forward_cc;
		}

		if (isEmpty(json.saved_forward_bcc)) {
			delete json.saved_forward_bcc;
		}

		if (isPresent(json.department_name)) {
			delete json.department_name;
		}

		// If default category or sub_category field has changes, should pass all 3 keys to BE json to handle duplicate choices scenario.
		if (isPresent(json.category) || isPresent(json.sub_category) || isPresent(json.item_category)) {
			json.category = record.category;
			json.sub_category = record.subCategory;
			json.item_category = record.itemCategory;
		}

		// If groupId is changed in property form, we should always send latest responderId from UI to BE,
		// so that we can avoid 400 bad request for agent group mismatch in BE validations.
		if (!adapterOptions?.isEditForm && isPresent(json.group_id) && (json.responder_id === undefined)) {
			json.responder_id = null;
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
		let isEdit = !record.isNew;

		// We need to set only custom fields attributes which are having values, otherwise backend will through errors.
		if (isPresent(json.custom_fields)) {
			json.custom_fields = serializeCustomFields(this.store, json.custom_fields, {
				momentService: this.moment,
				module: 'ticket',
				removePrefix: true ,
				isEdit: isEdit,
				convertNumberToString: true
			});
		}

		// To support silent close action from ticket detail's quick action.
		if(adapterOptions?.disableNotification) {
			json.disable_notification = adapterOptions.disableNotification;
		}

		if(adapterOptions?.set_status) {
			json.status = adapterOptions.set_status;
		}

		json = excludeHiddenFields(json, record.br_hidden_fields, 'ticket');
		if(this.currentAccount.isD42Enabled) {
			delete json.assets;
			delete json.associated_cis_and_services_ids;
        }

		return json;
	}

	normalizeResponse(store, ModelClass, payload, id, requestName) {
		/**
		 * For an oncall ticket, acknowledged_by_id will have either null or actual value in the api response.
		 * If the ticket has no oncall group, acknowledged_by_id will not come in the api response.
		 */
		if(payload.ticket && id) {
			payload.ticket.is_oncall = !(payload.ticket.acknowledged_by_id === undefined);
		}
		return super.normalizeResponse(store, ModelClass, payload, id, requestName);
	}

	normalize(_model, dataHash) {
		if(dataHash.custom_fields) {
			dataHash.saved_custom_fields = deepCloneNestedObject(dataHash.custom_fields);
		}
		return super.normalize(...arguments);
	}
}
