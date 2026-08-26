import Model, { attr } from '@ember-data/model';

export default class communicationChannelModel extends Model {
	@attr('string') channelType;
	@attr('array') notifiers;
	@attr('raw', { defaultValue: () => {} }) metaInfo;
}
