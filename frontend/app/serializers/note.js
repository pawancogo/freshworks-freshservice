import ApplicationSerializer from './application';

import { camelCaseToSnakeCase } from 'freshservice/utils/common';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';
import { extractFromAutoCompleteField } from 'freshservice/utils/model-serializer-util';
import { serializeAttachments } from 'freshservice/utils/serializer-utils/serialize-attachments';

export default class NoteSerializer extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {
	attrs = {
		attachments: {
			serialize: 'id',
			deserialize: 'records'
		},
		// when receiving from API
		cloudFiles: {
			deserialize: 'records'
		},
		// when sending to API
		cloudAttachments: {
			serialize: 'records'
		}
	}

	// private methods
	_normalizePayload(payload) {
		payload.notes.forEach(this._normalizeNote.bind(this));
	}

	_normalizeNote(note) {
		note.notify_emails = note.notify_emails?.map?.((email) => ({ value: this._getEmail(email) }));
	}

	_getEmail(email) {
		const match = email.match(/<([^>]+)>/);
		if (match?.length) {
			email = match[1];
		}
		return email;
	}

	_getViewPayload(json, record) {
		let obj = {};
		let attributes = ['attachments', 'notifyEmails', 'body', 'cloudAttachments', 'private'];
		attributes.forEach(attribute => {
			let data = json[camelCaseToSnakeCase(attribute)] || record[attribute];
			let props = record.changedAttributes();

			if((data && data.length) || (attribute === 'private' && (attribute in props))) {
				obj[camelCaseToSnakeCase(attribute)] = data;
			}
		});

		if(!record.isNew) {
			delete obj.notify_emails;
		}

		return obj;
	}

	// class methods
	normalizeCreateRecordResponse(store, primaryModelClass, payload) {
		this._normalizeNote(payload.note);
		return super.normalizeCreateRecordResponse(...arguments);
	}

	normalizeUpdateRecordResponse(store, primaryModelClass, payload) {
		this._normalizeNote(payload.note);
		return super.normalizeUpdateRecordResponse(...arguments);
	}

	normalizeQueryResponse(store, primaryModelClass, payload) {
		this._normalizePayload(payload);
		return super.normalizeQueryResponse(...arguments);
	}

	serialize(snapshot, options) {
		let json = super.serialize(snapshot, options);
		extractFromAutoCompleteField(json, { searchKey: 'value', type: 'email', key: 'notify_emails' });
		json = serializeAttachments(json);
		json = this._getViewPayload(json, snapshot.record);
		return json;
	}
}
