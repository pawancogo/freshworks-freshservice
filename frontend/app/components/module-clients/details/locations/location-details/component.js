import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';

export default class LocationDetailsComponent extends Component {
	@service store;
	@service intl;
	@service('clients') clientsService;
	@service router;
	@service flashMessages;
	@tracked locationModel;

	get isPrimary() {
		return this.args.clientModel?.primaryLocationId === +this.locationModel?.id;
	}

	get canShowMoreOptions() {
		return !this.isInitDataLoading && (this.clientsService.canManageLocations || (this.clientsService.canManageClients && !this.isPrimary));
	}

	get canDelete() {
		return this.clientsService.canManageLocations && !this.isPrimary;
	}

	locationDetailFields = [
			{
				id: 'contact_name',
				label: this.intl.t('fs.modules.Contact'),
				valueKey: 'contactName',
			},
			{
				id: 'email',
				label: this.intl.t('fs.common.email'),
				valueKey: 'email',
			},
			{
				id: 'location_address',
				label: this.intl.t('fs.clients.details.cards.fields.location_address'),
				valueKey: 'addressline',
			},
			{
				id: 'country',
				label: this.intl.t('fs.clients.details.cards.fields.country'),
				valueKey: 'country',
			},
			{
				id: 'state',
				label: this.intl.t('fs.clients.details.cards.fields.state'),
				valueKey: 'state',
			},
			{
				id: 'city',
				label: this.intl.t('fs.clients.details.cards.fields.city'),
				valueKey: 'city',
			},
			{
				id: 'postal_code',
				label: this.intl.t('fs.clients.details.cards.fields.postal_code'),
				valueKey: 'zipcode',
			},
		];
	

	// FOR TASKS ON PAGE LOAD & INITIAL SHIMMER
	get isInitDataLoading() {
		return this.getLocationDetails.isRunning;
	}

	constructor() {
		super(...arguments);
		this.getLocationDetails.perform();
	}

	@task(function* () {
		try {
			let locationModel = yield this.store.findRecord(
				'location',
				this.args.locationId,
				{
					adapterOptions: {
						clientId: this.args.clientId,
					},
				}
			);
			this.locationModel = locationModel;
		} catch (err) {
			this.args.backCallback?.();
			this.router.transitionTo({
				queryParams: {
					selected_item: null
				}
			});
			if (err.errors?.[0]?.status === '404') {
				this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
				return;
            }
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}

	})
	getLocationDetails;
}
