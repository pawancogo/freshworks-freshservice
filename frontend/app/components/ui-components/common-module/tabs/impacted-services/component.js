import Component from '@glimmer/component';

import { A } from '@ember/array';
import { action } from '@ember/object';
import { underscore } from '@ember/string';
import { pluralize } from 'ember-inflector';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { timeout, task, all } from 'ember-concurrency';

import { DEBOUNCE_DELAY, SERVICE_CMDB_TYPE, SERVICE_ENTITY_CONFIG, getImpactTypes } from 'freshservice/constants/tcpr/details/common';

export default class EntityDetailsTabsImpactedServiceComponent extends Component {
	@service('agents-groups') agentsGroups;
	@service('services') servicesService;
	@service store;
	@service currentAccount;
	@service currentUser;
	@service flashMessages;
	@service intl;
	@service fetch;

	@tracked impactedServices = A([]);
	@tracked toggleServiceModel = false;
	@tracked loanerServiceTypeId;
	@tracked serviceTypeModel = null;
	@tracked linkedService;
	@tracked toggleConfirmRemoveServiceModal = false;

	updateTabCount = this.args.updateTabCount;
	moduleName = this.args.moduleName;
	modulePlural = pluralize(this.args.moduleName);
	impactTypes = getImpactTypes(this.intl);

	get parentModel() {
		return this.args.model || this.args.parentModel;
	}

	get hasServiceAwareness() {
		return this.currentAccount.hasFeature('service_awareness');
	}

	get hasEditPermission() {
		return this.args.permissions.impactedServices.edit
	}

	get canViewCmdb() {
		return (
			this.currentAccount.isAssetManagementEnabled &&
			this.currentUser.hasAbility('view_ci')
		);
	}

	get showRefreshImpactedServices() {
		return this.moduleName === 'change' && this.canViewCmdb && this.hasEditPermission;
	}

	get showAssociateServiceBtn() {
		return this.canViewCmdb && this.isEntityNotArchived && this.hasEditPermission
	}

	get serviceOptionIdToSelect() {
		return this.serviceTypeModel.id;
	}

	get isEntityNotArchived() {
		return !this.parentModel.archived;
	}

	@task(function* () {
		[this.serviceTypeModel, this.impactedServices] = yield all([
			this.servicesService.getServiceAsset.perform(),
			this.store
				.query('associated-impacted-service', {
					modulePlural: this.modulePlural,
					entityId: this.parentModel.id
				})
				.then((response) => {
					return response.toArray();
				}),
			this.agentsGroups.taskInstance,
		]);
	}) loadLinkedServices;

	@(task(function* (servicesToAssociate) {
		const body = {
			item_ids: servicesToAssociate,
			...(this.moduleName === 'change' && { cmdb_request_type: SERVICE_CMDB_TYPE })
		};
		
		yield this.parentModel
			.associateImpactedServices(body)
			.then((data) => {
				this.serviceAssociateSuccessCB(
					data.associated_impacted_services,
					'associate',
					servicesToAssociate.length
				);
			})
			.catch((error) => {
				const limitExceededError = error?.errors?.find(error => 'impacted_services_limit_exceeded' === error.detail.code);
						const flashMessage =  limitExceededError ? `fs.${this.modulePlural}.impacted_services.limit_exceeded` : 'fs.errors.something_went_wrong';
				this.flashMessages.danger(this.intl.t(flashMessage));
			});
	}).drop()) associateService;


	@(task(function* () {
		/* The 'refresh impacted services' functionality is specific to the change module.
			As the backend provides a 202 no content response for this API, using it as a member action would result in an adapter error. 
			Therefore, we will utilize through fetch service. */
		yield this.fetch.request(`${this.modulePlural}/${this.parentModel.id}/refresh-impacted-services`)
			.then(() => {
				this.flashMessages.success(this.intl.t('fs.services.refresh_impacted_services_msg'));
			})
			.catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			});
	}).drop()) refreshImpactServices;

	async detachServiceSuccesCB(linkedService) {
		this.toggleConfirmRemoveServiceModal = false;
		let serviceObj = this.store.peekRecord(
			'associated-impacted-service',
			linkedService.id
		);
		document
			.querySelector(`#associated-service-${linkedService.id}`)
			.classList.add('transform-delete');
		await timeout(DEBOUNCE_DELAY);
		serviceObj.unloadRecord();
		this.updateTabCount(-1);
		this.impactedServices.removeObject(serviceObj);
		this.flashMessages.success(
			this.intl.t('fs.tickets.services.service_removed_successfully')
		);
	}

	serviceAssociateSuccessCB(associatedServices, actionType, updatedCount) {
		associatedServices.forEach((associatedService) => {
			associatedService[underscore(SERVICE_ENTITY_CONFIG[this.moduleName].id)] = this.parentModel.id;
			
			this.store.pushPayload({
				'associated-impacted-service': associatedService,
			});
		});
		this.toggleServiceModel = false;
		if (actionType === 'associate') {
			this.updateTabCount(updatedCount);
		}
		this.impactedServices = this.store.peekAll('associated-impacted-service').filterBy(SERVICE_ENTITY_CONFIG[this.moduleName].id, parseInt(this.parentModel.id));
		this.flashMessages.success(
			this.intl.t('fs.tickets.services.service_associated_successfully')
		);
	}

	@action
	didInsert() {
		this.loadLinkedServices.perform();
	}

	@action
	openServiceModal() {
		this.toggleServiceModel = !this.toggleServiceModel;
	}

	@action
	getAgentName(serviceAgentId) {
		return this.store.peekRecord('agent', String(serviceAgentId))?.name;
	}

	@action
	getGroupName(serviceGroupId) {
		return this.store.peekRecord('group', String(serviceGroupId))?.name;
	}

	@action
	onServiceAssociate(servicesToAssociate) {
		const servicesIdArray = servicesToAssociate.map((service) => service.id);
		this.associateService.perform(servicesIdArray);
	}

	@action
	closeServiceModal() {
		this.toggleServiceModel = false;
	}

	detachLinkedService() {
		const { requestId, type } = SERVICE_ENTITY_CONFIG[this.moduleName];

		this.parentModel.detachAsset({
			[requestId]: parseInt(this.linkedService.id),
			[type]: SERVICE_CMDB_TYPE,
		})
		.then(() => {
			this.detachServiceSuccesCB(this.linkedService);
		})
		.catch(() => {
			this.detachServiceFailureCB();
		});
	}

	detachServiceFailureCB() {
		this.toggleConfirmRemoveServiceModal = false;
		this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
	}

	@action
	getImpact(impactId) {
		return this.impactTypes[impactId];
	}

	@action
	removeService() {
		this.detachLinkedService(this.linkedService);
	}

	@action
	removeServiceConfirmation(linkedService) {
		this.linkedService = linkedService;
		this.toggleConfirmRemoveServiceModal = true;
	}

	@action
	serviceLinkUrl(id) {
		return this.hasServiceAwareness ? `/a/services/${id}` : `/cmdb/items/${id}`;
	}
}
