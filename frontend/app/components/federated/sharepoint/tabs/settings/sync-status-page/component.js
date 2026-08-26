import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { SYNC_STATUS_MAPPING, INPROGRESS_STATUS_CODES, SUCCEEDED_STATUS_CODES } from 'freshservice/constants/federated/sharepoint';
export default class FederatedSharepointTabsSettingsSyncStatusPageComponent extends Component {
	@service intl;
	@service currentAccount;

	syncStatusMapping = SYNC_STATUS_MAPPING();

	get model(){
		return this.args.model;
	}

	get accountUrl(){
		return `https://${this.model.domain}`;
	}

	get syncStatus(){
		return this.syncStatusMapping[this.syncHistory?.status];
	}

	get syncHistory(){
		return this.args.syncHistory;
	}

	get isInProgress(){
		return INPROGRESS_STATUS_CODES.includes(this.syncHistory?.status);
	}

	get isSyncFailed(){
		return this.syncHistory?.status==='FAILED';
	}

	get isSyncSucceeded(){
		return SUCCEEDED_STATUS_CODES.includes(this.syncHistory?.status);
	}

	get isEnhancedSharepointSyncLogsEnabled(){
		return this.currentAccount.hasTempFeature('mee_sharepoint_sync_logs');
	}

	get statusInfoMessage(){
		if(this.isInProgress){
			return this.intl.t('fs.federated.sharepoint.syncing_content_sub_text');
		}

		return this.isEnhancedSharepointSyncLogsEnabled
			? `${this.intl.t('fs.federated.sharepoint.last_synced')}: ${
					this.syncHistory?.startTime || '-'
			  }`
			: this.intl.t('fs.common.date.time', {
					absoluteDateTime: this.syncHistory?.startTime || '-',
			  });
	}
}
