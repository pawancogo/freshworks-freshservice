import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { reads } from 'macro-decorators';
import { inject as service } from '@ember/service';

export default class AppComponentsStatusPageIncidentComponent extends Component {
	@reads('args.statusIncident') statusIncident;
	@reads('args.statusPage') statusPage;
	@reads('args.source') source;

	@service intl;
	@service flashMessages;
	@service store;
	@service currentAccount;

	@tracked isResolveConfirmationShown = false;
	@tracked isDeleteConfirmationShown = false;
	@tracked isEditIncidentFormOpened = false;

	constructor() {
		super(...arguments);
		this.loadServicesComponents.perform();
	}

	/**
	 * deleting status-incident record
	 */
	 @(task(function* () {
		yield this.statusIncident
			.destroyRecord({
				adapterOptions: {
					page_id: this.statusPage.id,
					channel_id: this.source.id
				},
			})
			.then(() => {
				this.args.onDeleteSuccess();
				this.isDeleteConfirmationShown = false;
				this.flashMessages.success(
					this.intl.t('fs.status_page.incident.delete.success')
				);
			})
			.catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			});
	}).drop())
	deleteStatusIncident;

	@action
	closeModal() {
		this.isResolveConfirmationShown = false;
		this.args.onCloseModal();
	}

	@action
	showResolveConfirmation() {
		this.isResolveConfirmationShown = true;
	}

	@action
	showDeleteConfirmation() {
		this.isDeleteConfirmationShown = true;
	}

	@action
	hideResolveConfirmation() {
		this.isResolveConfirmationShown = false;
	}

	@action
	hideDeleteConfirmation() {
		this.isDeleteConfirmationShown = false;
	}

	@action
	showEditForm() {
		this.isEditIncidentFormOpened = true;
	}

	@action
	hideEditForm() {
		this.isEditIncidentFormOpened = false;
	}

	/**
	 * Fetching service component
	 */
	@task(function* () {
    yield this.args.statusPage?.components;
  }).drop() loadServicesComponents;
}
