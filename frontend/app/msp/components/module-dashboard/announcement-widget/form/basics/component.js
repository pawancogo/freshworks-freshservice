import { action } from '@ember/object';

import Basics from 'freshservice/components/module-dashboard/announcement-widget/form/basics/component';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class MSPBasics extends Basics {
	@extendForMSP(EXTENSION_TYPE.CHILD)
	includeManagedByField(){
		// In MSP mode, we don't need to include the managed by field as it is always GLOBAL_WORKSPACE_ID
	}

	@extendForMSP(EXTENSION_TYPE.CHILD)
	@action
	onProceed() {
		let hasError = true;
		if (this.validations.attrs.title.isValid && this.validations.attrs.bodyHtml.isValid) {
			hasError = false;
			this.args.goToNextTab();
		}
		this.args.updateSingleTabError('basics', hasError);
	}
}
