import Component from '@glimmer/component';
import { SYNC_STATUS_MAPPING } from 'freshservice/constants/federated/sharepoint';

export default class FederatedSharepointLogTableCellsSyncStatusComponent extends Component {

	syncStatusMapping = SYNC_STATUS_MAPPING(true);

	get value() {
		return this.args.value;
	}

	get syncStatus(){
		return this.syncStatusMapping[this.value];
	}
}
