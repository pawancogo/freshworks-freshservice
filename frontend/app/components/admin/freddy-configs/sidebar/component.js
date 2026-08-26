import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { REACT_COMPONENTS_MAP, LIFECYCLE_EVENTS } from 'freshservice/constants/react/render-component-map';

export default class AdminFreddyConfigsSidebarComponent extends Component {
	@service currentAccount;
	@service intl;
	@service('freddy/addon') freddyAddon;
	@service('freddy-configs-data') freddyConfigsData;

	@tracked showCopilotLicenseSlider = false;
	@tracked messagePort;

	virtualAgent = this.intl.t(`fs.servicebot.${this.currentAccount.hasTempFeature('mee_legacy_va_migrate') ? 'freddy_ai_agent' :'virtual_agent'}`);

	get reactWidgetComponentMap() {
		return REACT_COMPONENTS_MAP.copilotLicenseAssignment;
	}

	get hasVirtualAgentFeature() {
		return this.currentAccount.hasFeature('virtual_agent');
	}

	get availableCopilotLicenseCount() {
		return this.freddyConfigsData.apiData?.available_copilot_license_count ?? 0;
	}

	get hasAvailableCopilotLicenses() {
		return this.availableCopilotLicenseCount > 0;
	}

	@action
	openCopilotLicenseSlider() {
		this.logCopilotSliderOpened();
		this.showCopilotLicenseSlider = true;
	}

	// Instrumentation: Log copilot slider opened from Freddy page
	logCopilotSliderOpened() {
		this.freddyAddon.logMetricsApi.perform({
			path: '/single_click_copilot_license_assignment/slider_opened',
			payload: {
				source: 'freddy_page'
			}
		});
	}

	@action
	handleSliderOpenChange(isOpen) {
		this.showCopilotLicenseSlider = isOpen;
		
		// If slider is being closed, refresh data
		if (!isOpen) {
			this.freddyConfigsData.getAPIdata();
		}
	}

	@action
	eventLifecycleCallback(message, messagePort) {
		const action = message?.action;
		
		if (action === LIFECYCLE_EVENTS.componentMounted) {
			this.messagePort = messagePort;
			console.log('[CopilotLicenseSlider] Component mounted');
		}
		
		if (action === LIFECYCLE_EVENTS.componentUnmounted) {
			this.messagePort = null;
			console.log('[CopilotLicenseSlider] Component unmounted');
		}
	}

}
