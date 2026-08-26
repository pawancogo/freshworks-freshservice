import { Factory, association } from 'miragejs';

export default Factory.extend({
	afterCreate(associatedImpactedService) {
		if (!associatedImpactedService.service) {
			associatedImpactedService.update({
				service: association(),
			});
		}
	},
});
