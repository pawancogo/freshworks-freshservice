import faker from 'faker';
import { trait } from 'ember-cli-mirage';

import StatusEmbedFactory from './embed';
import { WIDGET_STYLES } from 'freshservice/constants/admin/status-page/embeds/widgets';

export default StatusEmbedFactory.extend({
	style() {
		return faker.random.number({ min: 1, max: 2 });
	},
	withSettings: trait({
		afterCreate(widget) {
			let position;
			if(widget.style === WIDGET_STYLES.BANNER) {
				position = faker.random.number({ min: 1, max: 2 });
			} else {
				position = faker.random.number({ min: 13, max: 15 });
			}
			widget.update({
				settings: {
					position,
					incident_text_color: '#ffffff',
					maintenance_text_color: '#ffffff',
					maintenance_bg_color: '#112233',
					incident_bg_color: '#112233'
				}
			})
		}
	}),
});
