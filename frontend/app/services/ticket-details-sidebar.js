import Service, { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { run } from '@ember/runloop';

/** Visibility of the ticket show page properties / right-hand sidebar (not Freddy Copilot). */
export default class TicketDetailsSidebarService extends Service {
	@tracked showSidebar = true;

	@service('copilot-sidebar') copilotSidebar;

	@action
	toggleSidebar(isOpen) {
		this.showSidebar = isOpen;

	}

	/** Opens the sidebar when collapsed (e.g. validation needs Properties visible, or default when entering ticket details). */
	expandSidebarIfCollapsed() {
		run.next(() => {
			if (!this.showSidebar) {
				this.showSidebar = true;
			}
		});
	}
}
