import { Factory, trait } from 'ember-cli-mirage';

export default Factory.extend({
	withZoom: trait({
		afterCreate(communication, server) {
			const metaStatus = communication?.attrs?.metaStatus;
			const statusToChannel = {
				started: 'withZoomStarted',
				ended: 'withZoomEnded',
			};
			const zoomTraitChannel = statusToChannel[metaStatus] || 'withZoomChannel';
			const communicationChannel = server.create(
				'communication-channel',
				zoomTraitChannel
			);
			communication?.update({
				communicationChannels: [communicationChannel],
			});
		},
	}),
});
