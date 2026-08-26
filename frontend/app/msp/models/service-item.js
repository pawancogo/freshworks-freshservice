import { attr } from '@ember-data/model';
import { A } from '@ember/array';
import ServiceItem from 'freshservice/models/service-item';

export default class MSPServiceItem extends ServiceItem {
	@attr('raw', {
		defaultValue() {
			return A([])
		}
	}) applicableToWorkspaceIds;
}

