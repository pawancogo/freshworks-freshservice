import Service, { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { scheduleOnce } from '@ember/runloop';
import { getModuleDataFromLS, setModuleDataInLS } from 'freshservice/utils/local-storage';

export const COPILOT_SIDEBAR_OPEN_LS = 'copilot_sidebar_open';
export default class CopilotSidebarService extends Service {
	@service currentUser;

	@tracked isOpen = false;
	@tracked moduleName;
	@tracked model;
	appDocumentWrapper = document.querySelector('#wrap[role="main"]');

	get isCopilotSidebarEnabled() {
		return this.model ? this.currentUser.isCopilotSidebarEnabled(this.model) : false;
	}

	@action
	saveOpenStateToLS(isOpen) {
		if(this.moduleName) {
			setModuleDataInLS(COPILOT_SIDEBAR_OPEN_LS, this.moduleName, String(isOpen));
		}
	}

	@action
	getOpenStateFromLS() {
		const stateFromLs = getModuleDataFromLS(COPILOT_SIDEBAR_OPEN_LS, this.moduleName, null);
		return (stateFromLs !== null && stateFromLs !== undefined) ? stateFromLs === 'true' : true;
	}

	@action
	toggleSidebar(isOpen) {
		this.isOpen = isOpen;
		this.saveOpenStateToLS(isOpen);

		if (this.appDocumentWrapper && this.isCopilotSidebarEnabled) {
			this.appDocumentWrapper.classList.toggle('copilot-sidebar-visible', isOpen);
			scheduleOnce('afterRender', () => window.dispatchEvent(new Event('resize'))); // eslint-disable-line ember/no-incorrect-calls-with-inline-anonymous-functions
		}
	}
}
