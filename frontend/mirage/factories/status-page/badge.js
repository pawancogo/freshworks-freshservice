import faker from 'faker';
import { trait } from 'ember-cli-mirage';

import StatusEmbedFactory from './embed';
import { TILE_STYLES } from 'freshservice/constants/admin/status-page/embeds/badge';

export default StatusEmbedFactory.extend({
	withCompactSettings: trait({
		afterCreate(badge) {
			badge.update({
				settings: {
					text_color: '#112233'
				}
			})
		}
	}),
	withHighlightedSettings: trait({
		afterCreate(badge) {
			badge.update({
				settings: {
					status_label: faker.random.word(),
					text_bg_color: '#ffffff',
					text_color: '#112233',
					rounded: faker.random.boolean(),
					display_timestamp: faker.random.boolean(),
					timestamp_color: '#8e9eaa'
				}
			})
		}
	}),
	withTileSettings: trait({
		afterCreate(badge) {
			const tileFormat = faker.random.number({ min: 1, max: 2 });
			const text = TILE_STYLES.LOGO_WITH_TEXT ? faker.random.word() : '';
			badge.update({
				settings: {
					tile_format: tileFormat,
					logo: null,
					display_timestamp: faker.random.boolean(),
					text
				}
			})
		}
	}),
});
