import ApplicationSerializer from './application';

import { isEmpty } from '@ember/utils';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';

import { isObjectEmpty } from 'freshservice/utils/common';

export default class RequesterSerializer extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {
	attrs = {
		location: {
			serialize: 'id',
			deserialize: 'records',
		},
		departmentId: 'department_ids'
	};

	normalize(store, requesterHash) {
		if (requesterHash?.location && isObjectEmpty(requesterHash.location)) {
			// backend is returning empty location object
			requesterHash.location = null;
		}

		if (isEmpty(requesterHash.department_ids)) {
			// backend is returning empty departments array if there are no departments associated
			requesterHash.department_ids = null;
		}
		return super.normalize(...arguments);
	}

	/**
	* -> For requesters API payload has 'results' as root key
	* -> For users API payload has 'users' as root key
	* Both the cases require root key changes for requesters
	*/
	normalizeResponse(store, primaryModelClass, payload, id, requestType) {
		if (requestType === 'query') {
			if (!payload.requesters) {
				if (payload.results) {
					payload.results.map((req) => { req.name = req.value });
					payload.requesters = payload.results;
					delete payload.results;
				} else if (payload.users) {
					payload.requesters = payload.users;
					delete payload.users;
				}
			}
		}
		return super.normalizeResponse(...arguments);
	}


	serialize(snapshot) {
		let json = super.serialize(...arguments);

		if (snapshot.adapterOptions.isAddNewRequesterPopUpSave) {
			// api expectations
			(json.work_phone_number = json.phone) && delete json.phone;
			(json.mobile_phone_number = json.mobile) && delete json.mobile;

			if (json.department_ids) json.department_ids = [+json.department_ids];

			// to skip mandatory field validations in BE before creating requester
			if (snapshot.adapterOptions.skipMandatoryFieldValidations) json.skip_mandatory_fields = true;
		}

		return json;
	}
}
