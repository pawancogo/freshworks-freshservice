import Model, { attr } from '@ember-data/model';

export default class SharerModel extends Model {
	@attr('string') name;
	@attr('string') email;
	@attr('string') avatarUrl;
	@attr('boolean') emailSubscription;
}
