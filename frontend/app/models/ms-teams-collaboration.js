import Model, { attr } from '@ember-data/model';
import { A } from '@ember/array';

export default class MsTeamsCollaboration extends Model {
	@attr('string') groupId;
	@attr('string') groupParentId;
	@attr('string') realmThreadUrl;
	@attr('string') realmChannelName;
	@attr('string') realmChannelUrl;
	@attr('string') initiator;
	@attr('raw', {
		defaultValue() {
			return A([]);
		},
	})
	members;
	@attr('number') memberCount;
}
