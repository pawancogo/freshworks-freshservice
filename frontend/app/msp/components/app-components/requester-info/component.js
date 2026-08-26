import RequesterInfoComponent from 'freshservice/components/app-components/requester-info/component';
import { getUserLink } from 'freshservice/utils/ticket-details-util';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class MspRequesterInfoComponent extends RequesterInfoComponent {
	
  @extendForMSP(EXTENSION_TYPE.CHILD)
	get profileLink() {
		return getUserLink(this.ticketModel, this.user.id, this.isPrimaryContactColumn, this.router, this.currentAccount);
	}

	get clientTitleAndLocation() {
		return [this.user?.jobTitle, this.user?.location?.name].filter((val) => !!val).join(' , ');
	}

	get isModernUI() {
		return window.mode === 'modern-ui';
	}
}