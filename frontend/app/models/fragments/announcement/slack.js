import Fragment from 'ember-data-model-fragments/fragment';
import { attr } from '@ember-data/model';
import { A } from '@ember/array';
export default class Slack extends Fragment {
	@attr('string') workspace_id;

	@attr('raw', {
		defaultValue() {
				return A([])
		}
	}) channel_ids;

	@attr('string') publish_type;

	@attr('raw', {defaultValue: null}) send_as;

	@attr('boolean') enabled;
}
