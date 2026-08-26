import { hasMany } from '@ember-data/model';
import ServiceComponentModel from './service-component';
import { fragment } from 'ember-data-model-fragments/attributes';
import { reads } from 'macro-decorators';
/**
 * StatusPage Service's groups and sub-groups
 */
export default class StatusGroupModel extends ServiceComponentModel {

	@hasMany('service-component', { polymorphic: true, inverse: 'statusGroup' }) components;
	@fragment('fragments/status-page/status-group-settings') settings;
	
	@reads('statusGroup.name') parentName;

	get level() {
		const level = this.statusGroup?.get('level');
		return level != undefined ? level+1 : 0;
	}

}
