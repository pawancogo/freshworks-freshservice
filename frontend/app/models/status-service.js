import ServiceComponentModel from './service-component';
import { attr, belongsTo } from '@ember-data/model';
import { inject as service } from '@ember/service';
import { fragment } from 'ember-data-model-fragments/attributes';
import { SERVICE_STATUS_ICON_MAP } from 'freshservice/constants/app-components/status-page';
/**
 * StatusPage Service
 */
export default class StatusServiceModel extends ServiceComponentModel {

	@service intl;

	@belongsTo('service', { async: true }) service;
	
	@attr('string') serviceName; // D42 service name (used in ITAM mode)
	@attr('number') status;
	// Service related settings
	@fragment('fragments/status-page/status-service-settings') settings;

	/**
	 * Overriding the method of service component model.
	 */
	get firstLevelParentName() {
		return this.intl.t('fs.common.ungrouped');
	}

	get icon(){
		return SERVICE_STATUS_ICON_MAP[this.status]
	}
}
