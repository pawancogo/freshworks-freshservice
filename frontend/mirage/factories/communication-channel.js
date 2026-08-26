import { Factory, trait } from 'ember-cli-mirage';
import faker from 'faker';

const ZOOM_META_INFO = {
	join_url: faker.internet.url(),
	meeting_id: faker.random.uuid().slice(0, 10),
	meeting_password: faker.internet.password(10),
	status: '',
	start_time: faker.date.past().toISOString(),
};

export default Factory.extend({
	notifiers() {
		return [];
	},
	withZoomStarted: trait({
		channelType: 'zoom',
		metaInfo: {
			...ZOOM_META_INFO,
			status: 'started',
		},
	}),
	withZoomEnded: trait({
		channelType: 'zoom',
		metaInfo: {
			...ZOOM_META_INFO,
			status: 'ended',
			transcript_count: 1,
		},
	}),
	withZoomChannel: trait({
		channelType: 'zoom',
		metaInfo: ZOOM_META_INFO,
	}),
});
