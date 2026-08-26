import ApplicationSerializer from './application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';

export default class AlertSerializer extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {
	attrs = {
		assets: {
			deserialize: 'records'
		}
	}
	// We normalize since response service modal has primary key as display_id and expects primary key to be present
	normalize(store, fieldHash) {
		if(fieldHash.assets?.length) {
			fieldHash.assets = fieldHash.assets.map((asset) => {
				return {
					display_id: asset.id
				}
			});
		} else {
			fieldHash.assets = [];
		}

		//Note : As the archived property is not coming through API for normal alerts,we set it to false by default here. Otherwise, update of UI won't happen after unarchival
		if(!fieldHash.archived){
			fieldHash['archived'] = false;
		}
		return super.normalize(...arguments);
	}
}
