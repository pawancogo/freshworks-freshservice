import ApplicationSerializer from './application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';

export default class PostIncidentReportSerializer extends ApplicationSerializer.extend(
	EmbeddedRecordsMixin
) {
	attrs = {
		user: {
			deserialize: 'records',
		},
		approvalStatus: 'approvalStatus',
	};

	serialize(snapshot, options) {
		if (snapshot.adapterOptions.isFreddyPirReportGenerated) {
			return {
				state: snapshot.attr('state'),
			};
		}

		return super.serialize(snapshot, options);
	}
}
