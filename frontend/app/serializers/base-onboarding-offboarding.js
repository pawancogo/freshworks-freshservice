import ApplicationSerializer from './application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';
import { nullifyEmptyObject } from 'freshservice/utils/common';
import { underscore } from '@ember/string';
import { pluralize } from 'ember-inflector';
export default class BaseOnboardingOffboarding extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {
  attrs = {
    initiator : {
			deserialize : 'records'
		}
  };

  normalizeQueryResponse(store, modelClass, payload, id, requestType) {
    const key = pluralize(underscore(modelClass.modelName));
    payload[key]?.forEach(request => nullifyEmptyObject(request, 'initiator'));
		return super.normalizeQueryResponse(store, modelClass, payload, id, requestType);
  }
}

