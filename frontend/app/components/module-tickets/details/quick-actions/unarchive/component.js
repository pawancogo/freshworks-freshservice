import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { getOwner } from '@ember/application';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';

export default class ModuleTicketsDetailsQuickActionsUnarchiveComponent extends Component {
	@service fetch;
	@service flashMessages;
	@service intl;
	@service router;
	@tracked showRestoreModal = false;

	get ticketModel() {
		return this.args.ticketModel;
	}

	@action
	openRestoreModal() {
		this.showRestoreModal = true;
	}

	closeRestoreModal() {
		this.showRestoreModal = false;
	}

	@action
	restore() {
		this.unarchiveTicket.perform();
	}

	@(task(function* () {
		yield this.ticketModel.unarchive().then(() => {
			this.closeRestoreModal();
			this.flashMessages.success(this.intl.t('fs.tickets.details.quick_actions.unarchive_ticket_success_message'));
			getOwner(this).lookup("route:tickets.show.index").refresh();
		}).catch(() => {
			this.closeRestoreModal();
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}).drop()) unarchiveTicket;
}
