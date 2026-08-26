import Model, { attr } from '@ember-data/model';
import { A } from '@ember/array';

export default class SlackCollaboration extends Model {
	@attr('string') groupId;
	@attr('string') realmThreadUrl;
	@attr('string') realmChannelName;
	@attr('string') realmChannelUrl;
	@attr('raw', {
		defaultValue() {
			return A([]);
		},
	})
	members;
	@attr('number') memberCount;
	@attr('string') initiator;
}
