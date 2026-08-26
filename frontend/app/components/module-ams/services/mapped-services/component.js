import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { A } from '@ember/array';
import { run } from '@ember/runloop';
import { task, all as taskAll } from 'ember-concurrency';

export default class ModuleAmsMappedServices extends Component {

	@service store;
	@service intl;
	@service flashMessages;
	@service currentAccount;
	@service('agents-groups') agentsGroups;
	@service('alert-integration') integrationService;
	@service('services') servicesService;

	perPageRecords = this.args.perPageRecords || 30;

	@tracked mappedServiceList = A([]);
	@tracked page = 1;
	@tracked totalCount = this.args.totalCount || 0;

	getServicesList(services) {
		this.store.pushPayload({ services });
		const serviceIds = services.map((service) => service.display_id);
		return this.store.peekAll('service').filter((service) => serviceIds.includes(+service.id));
	}

	@(task(function* (page = 1) {
		if (this.args.alert) {
			if (this.currentAccount.isD42Enabled) {
				// D42: fetch fresh business services using business_service_ids from alert show response
				const freshAlert = yield this.store.findRecord('alert', this.args.alert.id, { reload: true });
				const businessServiceIds = freshAlert.businessServiceIdArray || [];
				if (!businessServiceIds.length) {
					this.mappedServiceList = A([]);
					return;
				}

				if (this.currentAccount.hasTempFeature('itom_shm_default_status')) {
					const workspaceId = this.args.alert.workspaceId;
					const [businessServices] = yield taskAll([
						this.servicesService.getD42BusinessServiceDetails.perform(businessServiceIds.join(',')),
						this.store
							.query('service-health-status', { workspace_id: workspaceId })
							.catch(() => {
								this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
							}),
					]);
					this.mappedServiceList = businessServices;
				} else {
					this.mappedServiceList = yield this.servicesService.getD42BusinessServiceDetails.perform(businessServiceIds.join(','));
				}
			} else {
				// Non-D42: fetch fresh services for alert
				const [mappedServices] = yield taskAll([
					this.args.alert.fetchServices({ include: 'type_fields' }),
					this.servicesService.getServiceTypes.perform()
				]);

				if (!mappedServices?.services?.length) return;
				this.mappedServiceList = this.getServicesList(mappedServices.services);
			}
		} else {
			const [mappedServices] = yield taskAll([
				this.args.integration.fetchServices({ page, per_page: this.perPageRecords, include: 'type_fields' }),
				this.agentsGroups.taskInstance,
				this.servicesService.getServiceTypes.perform()
			]);

			if (!mappedServices?.services?.length) return;
			this.mappedServiceList = this.getServicesList(mappedServices.services);

			this.totalCount = mappedServices.meta?.total_items || 0;
		}
		const modelBodyEle = document.getElementsByClassName('ember-modal-body')[0];
		run.later(() => modelBodyEle?.scroll({ top: 0, behavior: 'smooth' }), 100);

	}).restartable()) fetchMappedServices;

	@action
	didInsert() {
		this.fetchMappedServices.perform();
	}

	@action
	onPageChange(page) {
		this.page = page;
		this.fetchMappedServices.perform(page);
	}
}
