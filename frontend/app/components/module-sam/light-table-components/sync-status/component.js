import Component from '@ember/component';
import { computed } from '@ember/object';
import {
	SAAS_MANAGEMENT_BASE_URL,
	SYNC_STATUS_TAB,
	SYNC_STATUSES,
	SYNC_STATUSES_CARD_STRINGS,
} from 'freshservice/constants/sam/sam-constants';

export default Component.extend({
	viewDetailsUrl: computed('value', 'overallStatus', function() {
		const [integrationId, configId] = [
			this.get('value.integrationId'),
			this.get('value.configId'),
		];
		return `${SAAS_MANAGEMENT_BASE_URL}?status=all_status&integration=${integrationId}&config=${configId}${SYNC_STATUS_TAB}`;
	}),
	overallStatus: computed('value.overallStatus', function() {
		return this.get('value.overallStatus');
	}),
	appUserSyncStatus: computed('value.appUserSyncStatus', function() {
		return this.get('value.appUserSyncStatus');
	}),
	appUserUsageSyncStatus: computed('value.appUserUsageSyncStatus', function() {
		return this.get('value.appUserUsageSyncStatus');
	}),
	cardStrings: computed('value', 'overallStatus', 'appUserSyncStatus', 'appUserUsageSyncStatus', function() {
		let headerKey = null;
		let footerKey = null;
		const total = this.get('value.totalUserCount');
		const overallStatus = this.get('overallStatus')?.toLowerCase();

		let cardStringObject = SYNC_STATUSES_CARD_STRINGS[overallStatus];

		if(overallStatus === SYNC_STATUSES.IN_PROGRESS) {
			const appUserSyncStatus = this.get('appUserSyncStatus')?.toLowerCase() || '';
			const appUserUsageSyncStatus = this.get('appUserUsageSyncStatus')?.toLowerCase() || '';

			if (appUserSyncStatus === SYNC_STATUSES.IN_PROGRESS ||
					appUserSyncStatus === SYNC_STATUSES.INCOMPLETE ||
					appUserSyncStatus === SYNC_STATUSES.FAILED) {
				if(total === 1) {
					headerKey = cardStringObject['type_1']['header_singular'];
				} else {
					headerKey = cardStringObject['type_1']['header'];
				}
				footerKey = cardStringObject['type_1']['footer'];
			} else if (appUserSyncStatus === SYNC_STATUSES.SUCCESS &&
					appUserUsageSyncStatus === SYNC_STATUSES.IN_PROGRESS) {
				headerKey = cardStringObject['type_2']['header'];
				footerKey = cardStringObject['type_2']['footer'];
			}
		}
		else {
			headerKey = (total === 1 && cardStringObject.header_singular) ?
					cardStringObject.header_singular :
					cardStringObject.header;
			footerKey = cardStringObject.footer;
		}

		return {
			header: this.get('intl').t(headerKey, {
				done: this.get('value.successUserCount'),
				total: this.get('value.totalUserCount'),
				leftOver: this.get('value.totalUserCount') -
						this.get('value.successUserCount'),
			}),
			footer: this.get('intl').t(footerKey, {
				leftOver: this.get('value.totalUserCount') -
						this.get('value.successUserCount'),
			})
		}
	})
});
