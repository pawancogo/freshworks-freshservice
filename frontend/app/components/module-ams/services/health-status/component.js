import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { underscore } from '@ember/string';
import ObjectProxy from '@ember/object/proxy';

import { StringUtils } from 'freshservice/utils/common';
import { SERVICE_TYPE_REF_ID, SERVICE_HEALTH_STATUS, HEALTH_STATUS_ENUM } from 'freshservice/constants/services/common';

export default class ModuleAmsServicesHealthStatusComponent extends Component {

	@service intl;
	@service store;
	@service currentAccount;

	get isSHMDefaultStatusEnabled() {
		return this.currentAccount.hasTempFeature('itom_shm_default_status');
	}

	get rawHealthStatus() {
		if (this.currentAccount.isD42Enabled) {
			return (this.args.row instanceof ObjectProxy)
				? this.args.row.get('health_status')
				: this.args.row.health_status;
		}
		const serviceTypeModel = this.store.peekAll('asset-type').findBy('assetTypeRefId', SERVICE_TYPE_REF_ID);
		const typeHealthKey = serviceTypeModel ? `health_${serviceTypeModel.id}` : 'health_status';
		const typeFields = (this.args.row instanceof ObjectProxy) ? this.args.row.get('typeFields') : this.args.row.typeFields;

		if (this.args.row instanceof ObjectProxy) {
			return this.args.row.get(typeHealthKey) ?? typeFields?.[typeHealthKey];
		}
		return this.args.row[typeHealthKey] ? this.args.row[typeHealthKey] : typeFields?.[typeHealthKey];
	}

	get serviceHealthStatus() {
		if (this.currentAccount.isD42Enabled && this.isSHMDefaultStatusEnabled) {
			// get from API populated store
			const serviceHealthStatuses = this.store.peekAll('service-health-status');
			return serviceHealthStatuses.find((s) => s.rank === this.rawHealthStatus) ?? null;
		} else if (this.currentAccount.isD42Enabled && !this.isSHMDefaultStatusEnabled) {
			// get from constant
			return SERVICE_HEALTH_STATUS[this.rawHealthStatus] ?? null;
		}
		return undefined;
	}

	get healthKey() {
		if (this.serviceHealthStatus) {
			return this.serviceHealthStatus?.name;
		}
		if (StringUtils.isString(this.rawHealthStatus)) {
			return underscore(this.rawHealthStatus);
		}
		return Object.keys(HEALTH_STATUS_ENUM).find((key) => HEALTH_STATUS_ENUM[key] === this.rawHealthStatus) ?? undefined;
	}

	get statusCellClass() {
		if (this.currentAccount.isD42Enabled) {
			return 'service-health-status-badge';
		}
		return `service-status-${this.healthKey} ember-badge ellipsis`;
	}

	get status() {
		if (this.serviceHealthStatus) {
			return this.serviceHealthStatus?.label ?? '-';
		}
		return this.healthKey ? this.intl.t(`fs.services.status.${this.healthKey}`) : '-';
	}
}
