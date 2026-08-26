import { COMPONENT_TYPES } from 'freshservice/constants/admin/status-page/common';
import ServiceComponent from 'freshservice/mirage/factories/service-component';

import faker from 'faker';
import { trait } from 'ember-cli-mirage';

export default ServiceComponent.extend({
	type() {
		return COMPONENT_TYPES.GROUP;
	},
	settings() {
		return {
			uptime_history: true,
			start_date: faker.date.past().toISOString(),
		};
	},
  withTwoServices: trait({
    afterCreate(group, server){
      group.update({
        components: server.createList('status-service', 2)
      })
    }
  }),

  withComponents: trait({
    afterCreate(group, server){
			const secondLevelGroup = server.create('status-group', 'withTwoServices');
			const servicesList = server.createList('status-service', 2);
			group.update({
				components: [secondLevelGroup, ...servicesList]
			})
		}
  }),
});