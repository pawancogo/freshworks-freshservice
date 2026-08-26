import RequesterCellComponent from 'freshservice/components/module-itil-common/ember-table-components/requester-cell/component';
import { getUserLink } from 'freshservice/utils/ticket-details-util';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class MspRequesterCellComponent extends RequesterCellComponent {
	@extendForMSP(EXTENSION_TYPE.CHILD)
	get requesterUrl() {
		return getUserLink(
			this.args.row,
			this.requester?.id,
			this.isPrimaryContactColumn,
			this.router,
			this.currentAccount
		);
	}

	@extendForMSP(EXTENSION_TYPE.CHILD)
	get requesterLocationId() {
		return this.requester?.locationId?.id || this.requester?.locationId;
	}

	@extendForMSP(EXTENSION_TYPE.CHILD)
	updateLocationPath(location) {
		this.locationPath = location.name;
	}
}
