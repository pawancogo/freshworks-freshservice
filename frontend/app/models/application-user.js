import Model, { attr, belongsTo } from '@ember-data/model';
import { validator, buildValidations } from 'ember-cp-validations';
import { computed } from '@ember/object';
import { inject as service } from '@ember/service';

const Validations = buildValidations({
	userId: validator('presence', true),
});

export default class ApplicationUser extends Model.extend(Validations) {
	@service intl;

	@attr('number') licenseId;
	@attr('number') userId;
	@attr('string') userName;
	@attr('number') departmentId;
	@attr('string') departmentName;
	@belongsTo('contract') license;
	@attr('date') createdAt;
	@attr('date') updatedAt;
	@attr('date') allocatedDate;
	@attr('date') firstUsed;
	@attr('date') lastUsed;
	@attr() sources;
	@attr() additionalData;
	@attr('string') state;

	@attr('number') usageData;

	@computed('usageData')
	get usageDataPercentage() {

		return this.usageData
			? `${this.usageData} %`
			: null;

	}

	get stalenessValue() {
		return this.state == 'Inactive'
			? this.intl.t('fs.applications.list.status_map.inactive_users')
			: this.intl.t('fs.ams.states.active');

	}
}
