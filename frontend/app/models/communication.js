import Model, { attr, hasMany } from '@ember-data/model';
import snakecaseCamelcase from 'freshservice/utils/snakecase-camelcase';

export default class CommunicationModel extends Model {
	@attr('raw', { defaultValue: () => {} }) meta;

	@hasMany('communication-channel') communicationChannels;
	/**
	 * Getter for Zoom Meeting Info
	 * Zoom communication will have only one communication channel which contains
	 * the metaInfo for the Zoom meeting.
	 */
	get zoomMeetingInfo() {
		const channel = this.communicationChannels.firstObject;
		if (channel?.metaInfo) {
			const { metaInfo } = channel;

			return snakecaseCamelcase(metaInfo);
		}
		return null;
	}
}
