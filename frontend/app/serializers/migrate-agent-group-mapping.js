import ApplicationSerializer from './application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';

export default class MigrateAgentGroupMapping extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {

	attrs = {
		sourceGroup: {
			embedded: 'always',
		},
		targetGroup: {
			embedded: 'always',
		},
	}
}
