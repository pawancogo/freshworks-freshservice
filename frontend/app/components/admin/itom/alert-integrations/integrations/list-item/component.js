import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action, set } from '@ember/object';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { SERVICE_MAPPING_TYPE } from 'freshservice/constants/services/common';
import { INTEGRATION_TOOL_LOGO_PATHS } from 'freshservice/constants/itom';
import {
	SUPPORT_ARTICLE_LINKS,
	AMS_NAMESPACE,
} from 'freshservice/constants/ams/common';
import {
	INTEGRATION_STATES,
	CUSTOM_SOURCE_NAMES,
} from 'freshservice/constants/ams/integration';
import { EMBER_ROUTES } from 'freshservice/constants/ember-route';
import { getAttrForLink, getFilterObject } from 'freshservice/utils/common';
import { APP_NAME } from 'freshservice/constants/app-constants';

export default class AdminItomAlertIntegrationsListItem extends Component {
	integrationStates = INTEGRATION_STATES;
	integrationToolLogoPaths = INTEGRATION_TOOL_LOGO_PATHS;
	integrationRoutes = EMBER_ROUTES.alert_integration;
	alertsRoutes = EMBER_ROUTES.alerts;
	alertsLinkClass = getAttrForLink('/a/alerts', 'alerts-link bold');
	servicesLinkClass = getAttrForLink('/a/services', 'services-link bold');
	knowMoreLink = getAttrForLink(
		SUPPORT_ARTICLE_LINKS.INTEGRATION,
		'bold',
		true,
	);
	appName = APP_NAME;

	@service currentAccount;
	@service currentUser;
	@service intl;
	@service router;
	@service flashMessages;
	@service store;
	@service services;
	@service('alerts') alertsService;

	@tracked disableIntegrationModalActive = false;
	@tracked detachConfirmationModal = false;
	@tracked isOpenServiceModal = false;
	@tracked isOpenMappedServiceModal = false;
	@tracked selectedIntegration = null;

	get hasServiceAwareness() {
		return this.currentAccount.hasFeature('service_awareness');
	}

	get isServicePresent() {
		return !!this.args.serviceModel;
	}

	get serviceId() {
		return this.args.serviceModel?.id;
	}

	get isAMSEnabledWs() {
		return this.currentAccount.hasWorkspaceFeature('alert_management');
	}

	get canManageAsset() {
		return this.services.canManageAsset();
	}

	get hasViewPrivilege() {
		return this.currentUser.hasAbility(
			'view_alerts',
			this.currentAccount.currentWorkspaceId,
		);
	}

	@(task(function* () {
		if (this.hasServiceAwareness && !this.args.service) {
			let integrationIds = [],
				mappedService;
			this.args.integrations.forEach((integration) => {
				if (integration.assetMappingSettings?.asset_id) {
					integrationIds.push(integration.id);
				}
			});
			if (integrationIds.length) {
				const mappedServices = yield this.services.getServiceWithIds.perform(
					integrationIds,
					{
						module_name: AMS_NAMESPACE,
						reqType: 'associations',
						forList: 'integrations',
					},
				);
				this.args.integrations.forEach((integration) => {
					mappedService = mappedServices.find(
						(service) =>
							service.id == integration.assetMappingSettings?.asset_id,
					);
					if (mappedService) {
						set(integration, 'service', mappedService);
					}
				});
			}
		}
	}).drop())
	initTask;

	constructor() {
		super(...arguments);
		this.initTask.perform();
	}

	canConfigureAms(integration) {
		return this.alertsService.canConfigureAms(integration.workspaceId);
	}

	@action isBlockedOrDraft(integration) {
		return (
			integration.state === INTEGRATION_STATES.BLOCKED ||
			integration.state === INTEGRATION_STATES.DRAFT
		);
	}

	@action
	getEditIntegrationURI(integration) {
		let editIntegrationURI = `/ws/${integration.workspaceId}/a/admin/itom/alert-integrations/${integration.id}`;
		editIntegrationURI =
			editIntegrationURI +
			(this.serviceId ? `?service_id=${this.serviceId}` : '');
		return editIntegrationURI;
	}

	@action
	getIntegrationBannerTxt(integration) {
		if (
			integration.settings.auth_type === CUSTOM_SOURCE_NAMES.email.toLowerCase()
		) {
			return this.hasServiceAwareness
				? this.intl.t(
						'fs.ams.admin.alert_integration.banner.email_content_with_service',
						{
							know_more_attr: this.knowMoreLink,
							service_attr: this.servicesLinkClass,
							alert_attr: this.alertsLinkClass,
						},
					)
				: this.intl.t('fs.ams.admin.alert_integration.banner.email_content');
		}
		return this.hasServiceAwareness
			? this.intl.t(
					'fs.ams.admin.alert_integration.banner.content_with_service',
					{
						know_more_attr: this.knowMoreLink,
						service_attr: this.servicesLinkClass,
						alert_attr: this.alertsLinkClass,
					},
				)
			: this.intl.t('fs.ams.admin.alert_integration.banner.content');
	}

	@action
	canShowActions(integration) {
		return this.args.serviceModel
			? this.isAMSEnabledWs &&
					this.alertsService.canConfigureAms(integration.workspaceId) &&
					this.currentAccount.currentWorkspaceId === integration.workspaceId
			: true;
	}

	@action
	canShowServiceAmsActions(integration) {
		if (this.currentAccount.isD42Enabled) {
			return false;
		}
		return (
			this.canShowActions(integration) && this.canConfigureAms(integration)
		);
	}

	@action
	canShowEditAction(integration) {
		return (
			this.canShowActions(integration) && this.canConfigureAms(integration)
		);
	}

	// Pause integration modal toggler
	@action
	toggleDisable(integration) {
		if (integration.state === INTEGRATION_STATES.ENABLED) {
			integration.state = INTEGRATION_STATES.DISABLED;
			integration.isPausing = true; //set temp state
			this.disableIntegrationModalActive = true;
		} else {
			integration.state = INTEGRATION_STATES.ENABLED;
			this.actions.confirmPauseIntegration.call(this, integration);
		}
	}

	// Undo 'isPausing' temp state on modal dismiss
	@action
	cancelPauseIntegration() {
		let pausingIntegration = this.args.integrations.findBy('isPausing');
		if (pausingIntegration) {
			pausingIntegration.state = INTEGRATION_STATES.ENABLED;
			pausingIntegration.isPausing = false;
		}
	}

	// Pause selected integration on modal confirmation
	@action
	confirmPauseIntegration(integration) {
		if (!integration) {
			integration = this.args.integrations.findBy('isPausing');
		}
		let isEnabled = integration.state === INTEGRATION_STATES.ENABLED;

		integration
			.save()
			.then(() => {
				const type = isEnabled ? 'enable' : 'disable';
				const successMsg = this.intl.t(
					`fs.ams.admin.integration.status_texts.${type}_success`,
				);

				this.flashMessages.clearMessages();
				this.flashMessages.success(successMsg);
			})
			.catch(() => {
				// revert state on failure
				const prevState = isEnabled
					? INTEGRATION_STATES.DISABLED
					: INTEGRATION_STATES.ENABLED;
				const failureMsg = this.intl.t(
					'fs.ams.admin.integration.status_texts.update_failed',
				);

				integration.state = prevState;
				this.flashMessages.clearMessages();
				this.flashMessages.danger(failureMsg);
			})
			.finally(() => {
				integration.isPausing = false; // revert temp state on completion
				this.disableIntegrationModalActive = false;
			});
	}

	@action
	isServiceMapped(integration) {
		if (this.currentAccount.isD42Enabled) {
			return false;
		}
		return (
			integration.assetMappingSettings?.type ===
			SERVICE_MAPPING_TYPE.DEFAULT_MAPPING
		);
	}

	@action
	isMultipleServicesMapped(integration) {
		return (
			integration.assetMappingSettings?.type ===
			SERVICE_MAPPING_TYPE.REGEX_MAPPING
		);
	}

	@action
	isNotMapped(integration) {
		return (
			integration.assetMappingSettings?.type === SERVICE_MAPPING_TYPE.NO_MAPPING
		);
	}

	@action
	showMultipleServicesMapped(integration) {
		if (this.currentAccount.isD42Enabled) {
			return false;
		}
		return (
			this.isMultipleServicesMapped(integration) &&
			this.canViewMultipleMappedServices(integration)
		);
	}

	@action
	showMapToService(integration) {
		if (this.currentAccount.isD42Enabled) {
			return false;
		}
		return this.canManageAsset && this.isNotMapped(integration);
	}

	@action
	showServiceSection(integration) {
		return (
			this.isServiceMapped(integration) ||
			this.showMultipleServicesMapped(integration) ||
			this.showMapToService(integration)
		);
	}

	@action
	canViewMultipleMappedServices(integration) {
		return (
			this.currentUser.hasAbility('view_alerts', integration.workspaceId) ||
			this.currentUser.hasAbility(
				'configure_alert_management',
				integration.workspaceId,
			)
		);
	}

	@action
	getServiceName(integration) {
		return this.args.serviceModel?.name || integration.service?.get('name');
	}

	@action
	getServiceId(integration) {
		return this.args.serviceModel?.id || integration.service?.get('id');
	}

	@action
	editIntegration(integration) {
		if (this.args.serviceModel) {
			window.location.href = this.getEditIntegrationURI(integration);
		} else {
			this.router.transitionTo(
				this.integrationRoutes.show.name,
				integration.id,
				{ queryParams: { service_id: this.serviceId } },
			);
		}
	}

	@action
	restrictAccordionToggle(e) {
		e.stopPropagation();
	}

	@action
	mapService(integration, e) {
		this.restrictAccordionToggle(e);
		this.selectedIntegration = integration;
		this.isOpenServiceModal = true;
	}

	@action
	showMappedService(integration, e) {
		this.restrictAccordionToggle(e);
		this.selectedIntegration = integration;
		this.isOpenMappedServiceModal = true;
	}

	@action
	closeServiceModal() {
		const filterValue =
			this.args.serviceModel?.id &&
			getFilterObject('asset_id', 'is_in', this.args.serviceModel?.id);
		this.isOpenServiceModal = false;
		this.detachConfirmationModal = false;
		this.isOpenMappedServiceModal = false;
		this.args.loadIntegrations(
			{
				page: this.args.page,
				per_page: this.args.perPage,
				filter: filterValue,
				module_name: 'services',
			},
			this.args.serviceModel,
		);
	}

	@action
	detachService(integration, e) {
		this.restrictAccordionToggle(e);
		this.selectedIntegration = integration;
		this.detachConfirmationModal = true;
	}

	@action
	confirmDetachIntegration() {
		this.selectedIntegration.assetMappingSettings = {
			type: SERVICE_MAPPING_TYPE.NO_MAPPING,
			module_name: 'services',
		};
		this.selectedIntegration.save().then(() => {
			this.closeServiceModal();
			this.flashMessages.success(
				this.intl.t(
					'fs.services.integration_map.detach_integration_success_message',
				),
			);
		});
	}
}
