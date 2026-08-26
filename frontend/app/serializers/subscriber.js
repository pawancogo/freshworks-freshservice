import ApplicationSerializer from './application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';
import { inject as service } from '@ember/service';

export default class SubscriberSerializer extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {

	@service currentAccount;

	attrs = {
		subscribedServices: {
			serialize: 'ids',
			deserialize: 'records'
		}
	}

	serialize() {
		const json = super.serialize(...arguments);
		const subscribedServiceIds = json.subscribed_service_ids;
		delete json.subscribed_service_ids;
		if (!this.currentAccount.hasTempFeature('itom_sp_asm')) {
			json.subscribed_services = subscribedServiceIds;
		}
		return json;
	}

}
