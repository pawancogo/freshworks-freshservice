import RequesterHoverCardComponent from 'freshservice/components/app-components/requester-hover-card/component';
import { getUserLink } from 'freshservice/utils/ticket-details-util';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class MspRequesterHoverCardComponent extends RequesterHoverCardComponent {
	
  @extendForMSP(EXTENSION_TYPE.CHILD)
	get profileLink() {
		return getUserLink(
			this.args.model,
			this.args.model[this.field].id,
			this.isPrimaryContactColumn,
			this.router,
			this.currentAccount
		);
	}
}