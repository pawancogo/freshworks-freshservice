import Model, { attr } from '@ember-data/model';
import Copyable from 'ember-data-copyable';

export default class CloudFile extends Model.extend(Copyable) {
	@attr('number') applicationId;
	@attr('string') name;
	@attr('string') attachmentUrl;
	@attr('string') provider;
	@attr('date') createdAt;
	@attr('date') updatedAt;

	get copyableOptions() {
		return { ignoreAttributes: [
			'id',
			'createdAt',
			'updatedAt'
		]}
	}
}
