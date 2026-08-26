import Model, { attr, belongsTo } from '@ember-data/model';
import { inject as service } from '@ember/service';
// eslint-disable-next-line ember/no-computed-properties-in-native-classes
import { computed } from '@ember/object';
import { validator, buildValidations } from 'ember-cp-validations';
import { SERVICE_STATUS_ICON_MAP } from 'freshservice/constants/app-components/status-page';
import { TEXT_FIELD_MAX_LENGTH } from 'freshservice/constants/admin/status-page/common';


const Validations = buildValidations({
	name: {
		validators: [
				validator('presence', {
						presence: true,
						ignoreBlank: true
				}),
				validator('length', {
						min: 1,
						max: computed('model.currentAccount', {
							get() {
								return TEXT_FIELD_MAX_LENGTH;
							}
						})
				})
		]
}
});

/**
 * StatusPage Services and groups
 */
export default class ServiceComponentModel extends Model.extend(Validations) {
	@service currentAccount;

	@attr('string') name;
	//0 - Service, 1 - Service Group(or sub-group)
	@attr('number') typeId;
	/**
	 * Status of StatusPage service and group (and sub-group)
	 * 1 - Operational, 5 - Under Maintenance, 10 - Performance Degraded, 20 - Partial Outage, 30 - Major Outage
	 */
	@attr('number') status;
	@attr('number') position;

	@belongsTo('status-group', {inverse: 'components'}) statusGroup;
	@belongsTo('status-page', {inverse: 'components'}) statusPage;

	get icon() {
		return SERVICE_STATUS_ICON_MAP[this.status]
	}

	get firstLevelParentName() {
		return '';
  }

 /**
	* To get the full path of a service.
	* for example if a service belongs to a subgroup and group its path will be like groupName/SubgroupName/serviceName.
	*/
 get fullParentName(){
	 if (this.statusGroup.content) {
		 const fullParentName = `${this.statusGroup.content.fullParentName}/${this.statusGroup.content.name}`;
		 if (fullParentName.startsWith('/')) {
			 return fullParentName.slice(1);
		 }
		 return fullParentName;
	 }
	 return this.firstLevelParentName;
 }

}
