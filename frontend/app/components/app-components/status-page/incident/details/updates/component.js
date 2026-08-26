import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';

export default class AppComponentsStatusPageIncidentDetailsUpdateComponent extends Component {
	PER_PAGE = 30;
	deletedStatusUpdate;
	disruptionAdapterOptions;

	@service store;
	@service flashMessages;
	@service intl;

	@tracked isDeleteConfirmationShown = false;
	@tracked reloadData = false;
	@tracked updateList = [];

	constructor() {
		super(...arguments);
		this.disruptionAdapterOptions = {
			page_id: this.args.statusPage.id,
			channel_id: this.args.source.id,
		};
	}

	get queryParams() {
		return {
			...this.disruptionAdapterOptions,
			perPage: this.PER_PAGE,
			incident_id: this.args.statusIncident.id
		};
	}

	get showAddUpdateLink() {
		return this.updateList.length && this.args.hasUpsertPermission;
	}

	@(task(function* () {
		yield this.deletedStatusUpdate
			.destroyRecord({
				adapterOptions: {
					...this.disruptionAdapterOptions,
					incident_id: this.args.statusIncident.id
				},
			})
			.then(() => {
				this.args.setReloadData(true);
				this.deletedStatusUpdate.unloadRecord();
			})
			.catch(() => {
				this.flashMessages.danger(
					this.intl.t('fs.status_page.tickets.widget.update.delete.failed')
				);
			});
		this.hideDeleteConfirmation();
	}).drop())
	deleteStatusUpdate;

	@action
	showDeleteConfirmation(model) {
		this.deletedStatusUpdate = model;
		this.isDeleteConfirmationShown = true;
	}

	@action
	hideDeleteConfirmation() {
		this.deletedStatusUpdate = null;
		this.isDeleteConfirmationShown = false;
	}

	@action
	checkForAddUpdateLink(optionList) {
		this.latestTimelineItemColor = optionList?.content[0]?.status?.content?.color;
		this.updateList = optionList;
	}
}
