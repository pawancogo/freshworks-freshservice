import Service, { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { debounce } from '@ember/runloop';
import { tracked } from '@glimmer/tracking';

const LAYOUT_MIN_WIDTH = 1600;
const RESIZE_DEBOUNCE_MS = 200;

/**
 * Coordinates ticket details properties sidebar & copilot sidebar
 */
export default class DetailsPaneManagerService extends Service {
	// TODO: Make it generic for all modules.
	@service('ticket-details-sidebar') ticketDetailsSidebar;
	@service('copilot-sidebar') copilotSidebar;
	@service('current-user') currentUser;

    wrap = document.querySelector('#wrap[role="main"]');

	@tracked moduleName;
	@tracked model;

		constructor() {
		super(...arguments);
		if (this.currentUser.copilotSidebarEnabledForAddon) {
			this.onWindowResize = this.onWindowResize.bind(this);
			window.addEventListener('resize', this.onWindowResize);
		}
	}

	onWindowResize(event) {
		// Ignore script-dispatched `resize` (e.g. copilot → sticky remeasure); real viewport resizes are `isTrusted`.
		if (event && event.isTrusted === false) {
			return;
		}
		debounce(this, this.setInitialPaneStates, RESIZE_DEBOUNCE_MS);
	}

	@action 
	initStates(moduleName, model) {
		this.moduleName = moduleName;
		this.model = model;
		this.setInitialPaneStates();
	}

	@action
	setInitialPaneStates() {
		this.copilotSidebar.moduleName = this.moduleName;
		this.copilotSidebar.model = this.model;

		if (this.isWideLayout) {
			this.copilotSidebar.toggleSidebar(this.copilotSidebar.getOpenStateFromLS());
		} else {
			this.copilotSidebar.toggleSidebar(false);
		}

		this.expandTicketDetailsSidebarIfCollapsed();
	}

	@action
	resetPaneStates() {
        this.wrap?.classList.toggle('copilot-sidebar-visible', false);
		this.ticketDetailsSidebar.showSidebar = true;
		this.copilotSidebar.moduleName = null;
		this.copilotSidebar.model = null;
		this.moduleName = null;
		this.model = null;
	}

	/**
	 * Toggle properties button - Its only for small screen layout
	 */
	@action
	toggleTicketDetailsSidebar() {
		if (!this.isWideLayout && this.currentUser.isCopilotSidebarEnabled(this.model)) {
			this.alternateBothPanes();
		}
	}

	/**
     * Toggle copilot button - For all screen sizes
     * 
     * Large screen layout: Properties pane is always open
     * 	Copilot open  -> Copilot closed 
     * Copilot closed -> Copilot open
	 * 
	 */
	@action
	toggleCopilotSidebar() {
		if(!this.currentUser.isCopilotSidebarEnabled(this.model)) {
			this.copilotSidebar.toggleSidebar(false);
			return;
		}
		if (!this.isWideLayout) {
			this.alternateBothPanes();
		} else {
			this.ticketDetailsSidebar.toggleSidebar(true);
			this.copilotSidebar.toggleSidebar(!this.copilotSidebar.isOpen);
		}
	}

	/**
	 * Open copilot sidebar without toggling — used by the card CTA button
	 * so that clicking while already open does not close it.
	 */
	@action
	openCopilotSidebar() {
		if (!this.currentUser.isCopilotSidebarEnabled(this.model)) {
			return;
		}
		if (!this.isWideLayout) {
			if (!this.copilotSidebar.isOpen) {
				this.copilotSidebar.toggleSidebar(true);
				this.ticketDetailsSidebar.toggleSidebar(false);
			}
		} else {
			this.ticketDetailsSidebar.toggleSidebar(true);
			this.copilotSidebar.toggleSidebar(true);
		}
	}


	/** 
     * In small screens - when either toggle is clicked both panes are alternated
     * Properties open + Copilot closed -> Properties closed + Copilot open
     * Properties closed + Copilot open -> Properties open + Copilot closed
     * Properties open + Copilot open (Should not happen)  -> Properties open + Copilot closed
     * Properties closed + Copilot closed (Should not happen) -> Properties open + Copilot closed
	*/
	alternateBothPanes() {
		const openCopilot = !this.copilotSidebar.isOpen && this.ticketDetailsSidebar.showSidebar;
		this.copilotSidebar.toggleSidebar(openCopilot);
		this.ticketDetailsSidebar.toggleSidebar(!openCopilot);
	}
	// RenderReactComponent still invokes this for mount/unmount; Copilot close is handled via `onClose` → handleCopilotSidebarClose.
	@action
	handleCopilotSidebarEventLifecycle() {}

	@action
	handleCopilotSidebarClose() {
		this.copilotSidebar.toggleSidebar(false);
		if (!this.ticketDetailsSidebar.showSidebar) {
			this.expandTicketDetailsSidebarIfCollapsed();
		}
	}

	@action
	expandTicketDetailsSidebarIfCollapsed() {
		this.ticketDetailsSidebar.expandSidebarIfCollapsed();

		if (!this.isWideLayout) {
			this.copilotSidebar.toggleSidebar(false);
		}
	}

	get isWideLayout() {
		return window.innerWidth >= LAYOUT_MIN_WIDTH;
	}

	willDestroy() {
		super.willDestroy?.(...arguments);
		if (this.currentUser.copilotSidebarEnabledForAddon) {
			window.removeEventListener('resize', this.onWindowResize);
			this.resetPaneStates();
		}
	}
}
