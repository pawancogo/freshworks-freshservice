import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import translatePaths from 'freshservice/utils/translate-path-value';
import { getLogsTableHeaders, LOGS_MODULE_CONFIG, SYNCING_STATUS_CODES, LOGS_LIMIT} from 'freshservice/constants/federated/sharepoint';
export default class FederatedSharepointTabsLogsComponent extends Component {
	@service intl;
	@service currentAccount;
	
	columns = translatePaths(getLogsTableHeaders(this.currentAccount), this.intl)

	// passing connectorId to the module config to identify the connector in the logs table
	// since from table view details button only we are opening the sync details modal from react mfe
	// and connectorId is required to fetch the sync logs from react mfe
	moduleConfig = { ...LOGS_MODULE_CONFIG, connectorId: this.args.model?.id };

	get syncHistories(){
		return this.args.syncHistories;
	}

	get lastSyncHistory(){
		return this.args.syncHistories?.length && this.args.syncHistories[0];
	}

	get isLastSyncFailed(){
		return this.lastSyncHistory.status === 'FAILED';
	}

	get lastSyncInfo(){
		return `${this.intl.t('fs.federated.sharepoint.last_synced')}: ${this.args.lastSyncInfo?.startTime || '-'}`;
	}

	get rows(){
		if(this.syncHistories?.length){
			let histories = this.syncHistories.filter(history=> !(SYNCING_STATUS_CODES.includes(history.status)));
			return histories.slice(0, LOGS_LIMIT);
		}
		return [];
	}

	get isEnhancedSharepointSyncLogsEnabled(){
		return this.currentAccount.hasTempFeature('mee_sharepoint_sync_logs');
	}

	get shouldShowSyncFailedMessage(){
		return this.isLastSyncFailed && this.isEnhancedSharepointSyncLogsEnabled;
	}
}
