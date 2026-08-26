import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action, set } from "@ember/object";
import { task } from 'ember-concurrency';
import { reads } from 'macro-decorators';
import { TAB_SETTINGS } from 'freshservice/constants/admin/status-page/manage';
import { SERVICE_COMPONENTS, workspaceIdFromUrl } from 'freshservice/utils/status-page';
import { COMPONENT_TYPES, MAX_SERVICES, STATUS_PAGES_ROUTES } from 'freshservice/constants/admin/status-page/common';
import { getStickyTopOffset } from 'freshservice/utils/common';
import { transitionToStatusPageRoute, getCurrentStatusPage } from 'freshservice/utils/modules/status-page/common';

export default class StatusPageServiceSettings extends Component {
	tabName = 'service-settings-pane';
	maxServices = MAX_SERVICES;

	@reads('args.model') statusPage;

	@service store;
	@service flashMessages;
	@service intl;
	@service router;
	@service currentAccount;

	@tracked isAddService = false;
	@tracked isAddGroup = false;
	@tracked showCancelDialog = false;
	@tracked initialComponents = {};
	@tracked transitionRoute = null;
	@tracked isReordering = false;
	@reads('router.currentRoute.name') currentRouteName;

	get isItamEnabled() {
		return this.currentAccount.hasTempFeature('itam_powered_from_device42');
	}

	get emptyState() {
		return TAB_SETTINGS.find(tab => tab.name === this.tabName)?.emptyState;
	}

	get disableUpdateSettings() {
		return this.isReordering || !SERVICE_COMPONENTS.hasDirtyCheck(this.statusPage?.components, this.initialComponents?.groups, this.initialComponents?.services) || (this.isAddService || this.isAddGroup);
	}

	get canShowEmptyState() {
		return this.statusPage.components?.length === 0 && !(this.isAddService || this.isAddGroup);
	}

	get showReorderButton() {
		return !(this.canShowEmptyState || this.isAddService || this.isAddGroup);
	}
	// To adjust the sticky header offset from the top of the page content area. 
	get stickyHeaderTop() { 
		// getStickyTopOffset gives the offset top height based on fixed banner elements
		// 83 is the static height of the configure service header. 
		return window.mode === 'modern-ui' ? getStickyTopOffset() + 83 : 155;
	}
	
	get isCrossWorkspaceServiceEnabled() {
		return this.currentAccount.hasTempFeature('itom_sp_xws_svccfg');
	}

	@task(function* () {
		yield this.statusPage.components;
		this.setInitialComponents();
	}).drop() loadStatusPageComponents;

	constructor() {
		super(...arguments);
		this.loadStatusPageComponents.perform();
		this.router.on('routeWillChange', this, (transition) => {
			if(this.transitionRoute) {
				return true;
			}
			else if(transition.from?.name != transition.to?.name && !this.disableUpdateSettings) {
				this.showCancelDialog = true;
				this.transitionRoute = transition.to.name;
				transition.abort();
			}
		});
	}

	setInitialComponents() {
		const groups = this.store.peekAll('status-group');
		const services = this.store.peekAll('status-service');
		set(this.initialComponents, 'componentIds', SERVICE_COMPONENTS.getComponentIds(this.statusPage.components));
		set(this.initialComponents, 'groups', groups);
		set(this.initialComponents, 'services', services);
	}

	@action
	onAddServices(selectedServices) {
		const servicesLength = SERVICE_COMPONENTS.getStatusServiceIds(this.statusPage.components)?.length;
		if((servicesLength + selectedServices.length) > this.maxServices) {
			this.flashMessages.danger(this.intl.t('fs.status_page.service_settings.info_message_services', {count: this.maxServices}));
		}
		else {
			let newServicePosition = this.statusPage.components.length;
			selectedServices.forEach(service => {
				const statusService = this.store.createRecord('status-service', {
					name: service.name,
					typeId: COMPONENT_TYPES.SERVICE,
					position: ++newServicePosition,
					service: service,
					status: 0
				});
				
			// Create settings fragment
			const settingsData = {};
			
			// Add workspace_id only if cross-workspace feature is enabled
			if (this.isCrossWorkspaceServiceEnabled) {
				let workspaceId = service.workspaceId;
				// Fallback logic: if no workspace specified, get from URL (non-multi-workspace) or use current workspace
				if (!workspaceId) {
					if (!this.currentAccount.isMultiWorkspaceMode) {
						workspaceId = workspaceIdFromUrl();
					} else {
						// In multi-workspace mode without explicit workspace, use current workspace
						workspaceId = this.currentAccount.currentWorkspaceId;
					}
				}
				settingsData.workspace_id = workspaceId;
			}
			
			if (this.isItamEnabled) {
			// ITAM mode: ONLY set external entity fields (Device42)
			// Do NOT send external_display_id or external_id - backend rejects them
			settingsData.external_entity_id = +service.id;
			settingsData.external_entity_type = 'device42_service';
			settingsData.external_entity_name = service.name; // Store D42 service name
		} else {
				// Legacy mode: ONLY set ITIL service fields
				// Do NOT send external_entity_id or external_entity_type
				settingsData.external_display_id = +service.displayId;
				settingsData.external_id = +service.id;
			}
				
				statusService.settings = this.store.createFragment(
					'fragments/status-page/status-service-settings', 
					settingsData
				);
				
				this.statusPage.components.pushObject(statusService);
			});
		}
		this.isAddService = false;
	}

	@action
	updateServiceSettings() {
		if (SERVICE_COMPONENTS.validateSave(this.statusPage.components)) {
			this.statusPage.updateServiceComponents(this.statusPage.serialize()).then(() => {
				SERVICE_COMPONENTS.rollback(this.statusPage.components);
				this.statusPage.hasMany('components').reload();
				this.setInitialComponents();
				this.transitionRoute = STATUS_PAGES_ROUTES.MANAGE_CONFIG;
				this.router.transitionTo(this.transitionRoute);
				this.flashMessages.success(this.intl.t('fs.status_page.update_success'));
			}).catch((resp) => {
				let errorMessage = this.intl.t('fs.errors.something_went_wrong');
				const validationError = resp.errors?.[0]?.detail;
				if(validationError && validationError.field && validationError.code) {
					const translationKey = `fs.status_page.service_settings.validations.${validationError.field}.${validationError.code}`;
					// Check if translation exists, fallback to generic error if not
					if(this.intl.exists(translationKey)) {
						errorMessage = this.intl.t(translationKey);
					}
				}
				this.flashMessages.danger(errorMessage);
			});
		}
	}

	@action
	onGroupSave(group) {
		const components = this.statusPage.components.length;
		group.position = components + 1;
		this.statusPage.components.pushObject(group);
		this.isAddGroup = false;
	}

	@action
	showReorderForm() {
		this.isReordering = true;
	}

	@action
	onReorderCancel() {
		this.isReordering = false;
	}

	@action
	rollbackServiceComponents() {
		const statusPage = getCurrentStatusPage(this.store, this.router);
		if (!statusPage) {
			return;
		}
		SERVICE_COMPONENTS.rollback(statusPage.components); // to rollback existing and newly added service components
		SERVICE_COMPONENTS.rollbackServicesAndGroups(this.initialComponents.groups, this.initialComponents.services); // rollbacks deleted components
		const prevServiceComponents  = SERVICE_COMPONENTS.constructInitialServiceComponents(this.initialComponents.componentIds, this.store);
		set(statusPage, 'components', prevServiceComponents);
		this.router.transitionTo(this.transitionRoute);
	}

	@action
	cancelTransition() {
		this.transitionRoute = null;
	}

	@action
	onCancel() {
		transitionToStatusPageRoute(this.router, STATUS_PAGES_ROUTES.MANAGE_CONFIG);
	}
}
