import Component from '@glimmer/component';
import { action } from '@ember/object';
import { REACT_COMPONENTS_MAP } from 'freshservice/constants/react/render-component-map';
import { inject as service } from '@ember/service';

export default class FreddyConfigsStateStsDisablePopupComponent extends Component {
	@service currentAccount;
	@service flashMessages;
	@service intl;

	get popupMap() {
		return REACT_COMPONENTS_MAP.copilotDisablePopup;
	}

	get isOpen() {
		return this.args.open;
	}

	@action
	handleOpenChange(isOpen) {
		this.args.setPopupOpen(isOpen);
		if (!isOpen) {
			this.args.setToggleState(true);
			this.currentAccount.overrideAccountAttribute('similar_incident_suggester_enabled', true);
		}
	}


	@action
	handleProceed() {
		this.args.setToggleState(false);
		this.flashMessages.success(this.intl.t('freddy_configs.similar_ticket_suggester_banner.disable_sts'));
		this.currentAccount.overrideAccountAttribute('similar_incident_suggester_enabled', false);
		this.args.setPopupOpen(false);
	}

	@action
	lifecycleCallback() {}
}
