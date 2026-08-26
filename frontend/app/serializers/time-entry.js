import ApplicationSerializer from './application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';
import { isEmpty, isPresent } from '@ember/utils';

export default class TimeEntrySerializer extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {
	attrs = {
		task: {
			deserialize: 'records'
		},
		agent: {
			deserialize: 'records'
		}
	}

	serialize(snapshot, options) {
		let json = super.serialize(snapshot, options);

		if(isEmpty(json.time_spent)) {
			delete json.time_spent;
		}

		if(isPresent(json.custom_fields)) {
			this.checkAndClearEmptyURLField(json.custom_fields)
		}

		return json;
	}

	checkAndClearEmptyURLField(custom_fields) {
		let urlFields = this.store.peekAll('timeEntryFormField').filterBy('domType', 'url');
		urlFields.forEach(urlField => {
			let fieldName = urlField.name.replace('cf_', '');
			if(isEmpty(custom_fields[fieldName])) {
				custom_fields[fieldName] = null
			}
		})
	}
}
