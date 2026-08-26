import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action, set } from '@ember/object';
import { later } from '@ember/runloop';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { reads } from 'macro-decorators';
import {
	SEND_VERIFICATION_EMAIL_SCHEMA,
	SIDEBAR_CONTENT,
	TYPE_FORM_SCHEMA,
	SUBSCRIBER_STATUS_LABEL,
	SUBSCRIBER_GROUP_STATUS_LABEL,
	SUBSCRIBER_FORM_TYPES,
	INDIVIDUAL_TYPE_MAP,
	INDIVIDUAL_TYPE_LABELS,
	GROUP_TYPE_MAP,
	GROUP_NUMERIC_TYPE_MAP,
	GROUP_TYPE_LABELS,
	SUBSCRIBERS_LIST_ACTIVE_TAB,
	SUBSCRIBER_FORM_AUTOCOMPLETE_URL,
} from 'freshservice/constants/admin/status-page/subscriber';
import { COMPONENT_TYPES } from 'freshservice/constants/admin/status-page/common';
import {
	buildStatusPageBreadcrumbs,
	transitionToStatusPageRoute,
	getCurrentStatusPage,
	getStatusPageIdFromRoute,
} from 'freshservice/utils/modules/status-page/common';
import { STATUS_PAGES_ROUTES } from 'freshservice/constants/admin/status-page/common';
import { getAttrForLink, getStickyTopOffset } from 'freshservice/utils/common';
import { workspaceUrlPrefix, getWorkspaceIdFromPath } from 'freshservice/utils/workspace';
import { navigateToReactRoute } from 'freshservice/utils/routes';
import { EMAIL_VALIDATION_REGEX } from 'freshservice/constants/app-constants';

// Unified form for subscriber (email) and subscriber-group (agent/requester/stakeholder group) create & edit.

export default class SubscribersFormSubscriberComponent extends Component {
	@service router;
	@service store;
	@service flashMessages;
	@service intl;
	@service fetch;

	@tracked serviceComponents = [];
	@tracked showError = false;
	@tracked isPageLoaded = false;
	@tracked showInternalUserConfirmDialog = false;
	@tracked _internalUserConfirmMessage = '';
	@tracked statusPageId = null;

	/**
	 * Last internal-only validation for the current email (blur prefetch or prior save).
	 * Reused on save when email matches to skip a duplicate autocomplete request.
	 * Shape: { email, allowed, showConfirmation?, isAgent? }
	 */
	@tracked prefetchInternalValidationResult = null;

	@reads('args.model') model;
	@reads('router.currentRoute.name') currentRouteName;

	sendVerificationEmailSchema = SEND_VERIFICATION_EMAIL_SCHEMA;

	constructor() {
		super(...arguments);
		this.statusPageId = this.args.statusPage?.id || getStatusPageIdFromRoute(this.router);
	}

	@action
	onFormUpdate(model, property, value) {
		set(model, property, value);
		if (this.isGroupModel && property === 'externalReference') {
			set(model, 'name', value?.value ?? '');
		}
		model.send('becomeDirty');
	}

	get isGroupModel() {
		return this.model?.constructor?.modelName === 'subscriber-group';
	}

	get workspaceId() {
		return getWorkspaceIdFromPath();
	}

	get subscribersListUrl() {
		return `/ws/${this.workspaceId}/admin/status-pages/${this.statusPageId}/subscribers`;
	}

	get activeTab() {
		return this.isGroupModel
			? SUBSCRIBERS_LIST_ACTIVE_TAB.SUBSCRIBER_GROUPS
			: SUBSCRIBERS_LIST_ACTIVE_TAB.SUBSCRIBERS;
	}

	// requester groups autocomplete url
	get requesterGroupsAutocompleteUrl() {
		return SUBSCRIBER_FORM_AUTOCOMPLETE_URL.REQUESTER_GROUPS;
	}

	// agent groups autocomplete url (workspace scoped when available)
	get agentGroupsAutocompleteUrl() {
		const path = SUBSCRIBER_FORM_AUTOCOMPLETE_URL.AGENT_GROUPS;
		const ws = this.workspaceId;
		return ws != null ? `${path}?workspace_id=${ws}` : path;
	}

	get isStakeholderRoute() {
		return this.formTypeKey === SUBSCRIBER_FORM_TYPES.STAKEHOLDER;
	}

	get formTypeKey() {
		if (this.model?.isNew) {
			return this.model.subscriberFormRouteType
				?? (this.isGroupModel ? SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP : SUBSCRIBER_FORM_TYPES.SUBSCRIBER);
		}
		const type = Number(this.model?.type);
		if (this.isGroupModel) {
			return GROUP_TYPE_MAP[type] ?? SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP;
		}
		return INDIVIDUAL_TYPE_MAP[type] ?? SUBSCRIBER_FORM_TYPES.SUBSCRIBER;
	}

	get typeSchema() {
		return TYPE_FORM_SCHEMA[this.formTypeKey];
	}

	/** New-record fields from schema (email and/or group autocompletes by type). */
	get newSubscriberFields() {
		if (!this.isNew || !this.typeSchema?.fields?.length) {
			return [];
		}
		return this.typeSchema.fields;
	}

	get isNew() {
		return Boolean(this.model?.isNew);
	}

	get title() {
		return this.isNew
			? this.intl.t(this.typeSchema.meta.titleKey)
			: this.model?.name || this.model?.email;
	}

	get addButtonKey() {
		return this.typeSchema.meta.addButtonKey;
	}

	get showStakeholderToggle() {
		if (this.model?.isNew) return false;
		const key = this.formTypeKey;
		if (this.isGroupModel) return key === SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP || key === SUBSCRIBER_FORM_TYPES.STAKEHOLDER_GROUP;
		return key === SUBSCRIBER_FORM_TYPES.REQUESTER || key === SUBSCRIBER_FORM_TYPES.STAKEHOLDER;
	}

	get isStakeholderFromModel() {
		return this.formTypeKey === SUBSCRIBER_FORM_TYPES.STAKEHOLDER || this.formTypeKey === SUBSCRIBER_FORM_TYPES.STAKEHOLDER_GROUP;
	}

	get breadcrumbs() {
		const crumbs = buildStatusPageBreadcrumbs('SUBSCRIBER_FORM', this.currentRouteName, this.intl, {
			dynamicTitle: this.title,
			workspaceId: this.workspaceId,
			statusPageId: this.statusPageId,
		});

		const subscribersCrumb = crumbs.find(
			c => c.linkToPjax?.transitionTo?.name === 'admin.status-pages.show.subscribers.index'
		);
		if (subscribersCrumb) {
			const activeTabParam = this.isGroupModel
				? `?${new URLSearchParams({ active_tab: this.activeTab }).toString()}`
				: '';
			const url = `/b/ws/${this.workspaceId}/admin/status-pages/${this.statusPageId}/subscribers${activeTabParam}`;
			delete subscribersCrumb.linkToPjax;
			subscribersCrumb.reactPjax = {
				transitionTo: JSON.stringify({ name: url }),
				models: [],
				href: url,
			};
		}

		return crumbs;
	}

	get isSubmitDisabled() {
		return !this.model?.hasDirtyAttributes || !this.serviceComponents?.length;
	}

	get sidebar() {
		return SIDEBAR_CONTENT;
	}

	get addServicesLink() {
		const prefix = `/${workspaceUrlPrefix(true)}`;
		const route = `/a/admin/status-pages/${this.statusPageId}/manage/services`;
		return getAttrForLink(`${prefix}${route}`, 'add-service-link');
	}

	get canShowAlertBanner() {
		return (
			this.model?.isNew &&
			this.args.statusPage?.private &&
			this.formTypeKey === SUBSCRIBER_FORM_TYPES.SUBSCRIBER
		);
	}

	get stickyHeaderTop() {
		return getStickyTopOffset();
	}

	get typeOfSubscriber() {
		const labels = this.isGroupModel ? GROUP_TYPE_LABELS : INDIVIDUAL_TYPE_LABELS;
		const label = labels[this.formTypeKey];
		return label ? this.intl.t(label) : '';
	}

	get statusBadge() {
		if (this.model?.isNew) {
			return null;
		}
		const labels = this.isGroupModel ? SUBSCRIBER_GROUP_STATUS_LABEL : SUBSCRIBER_STATUS_LABEL;
		return labels[this.model?.status];
	}

	// Show a inline message in edit mode,if verification required is opted for the group subscriber.
	get showVerificationRequiredAlert() {
		return this.isGroupModel && this.model.verificationRequired && !this.model.isNew;
	}

	@action
	handleEmailBlur() {
		const model = this.model;
		const email = model?.email?.trim();
		if (!email || this.prefetchInternalOnlyValidation.isRunning) {
			return;
		}
		const cached = this.prefetchInternalValidationResult;
		if (cached?.email === email) {
			return;
		}
		// Format check only — no full model.validate (avoids surfacing errors before submit).
		if (!EMAIL_VALIDATION_REGEX.test(email)) {
			return;
		}
		// restrict_to_internal_users is evaluated inside prefetchInternalOnlyValidation / resolveInternalOnlyEmail.
		this.prefetchInternalOnlyValidation.perform(model);
	}

	/**
	 * Internal-only email policy: direct save, block external, or require confirmation modal.
	 * Does not open the dialog or toast (blur prefetch + save path).
	 */
	async resolveInternalOnlyEmail(model) {
		const settings = this.args.statusPage?.settings;

		if (!settings?.restrict_to_internal_users) {
			return { allowed: true };
		}

		const email = (model.email || '').trim();
		const emailDomain = email.split('@')[1]?.toLowerCase();
		
		const internalDomains = (settings.internal_email_domains || []).map(d =>
			d.toLowerCase()
		);
		const isInternalDomainMatch = internalDomains.some(domain => {
			if (domain.startsWith('*.')) {
				const baseDomain = domain.slice(2);
				return (emailDomain?.endsWith(`.${baseDomain}`) || emailDomain === baseDomain);
			}
		
			return emailDomain === domain;
		});
		
		if (isInternalDomainMatch) {
			return { allowed: true };
		}

		const searchResponse = await this.fetch.request(
			`search/autocomplete/requesters?q=${encodeURIComponent(email)}`,
			{ method: 'GET' },
		);
		const matchedUser = Array.isArray(searchResponse.results)
			? searchResponse.results.find(
					(r) => r.email === email && !r.deleted && !r.forgotten,
				)
			: null;
		if (matchedUser) {
			return {
				allowed: false,
				showConfirmation: true,
				isAgent: matchedUser.helpdesk_agent,
			};
		}
		return { allowed: false, showConfirmation: false };
	}

	/** Blur: prefetch autocomplete + cache result when internal-only applies; no modal or toast. */
	@(task(function* (model) {
		const settings = this.args.statusPage?.settings;
		if (!settings?.restrict_to_internal_users) {
			return;
		}
		const email = (model.email || '').trim();
		const validation = yield this.resolveInternalOnlyEmail(model);
		this.prefetchInternalValidationResult = { email, ...validation };
	}).restartable())
	prefetchInternalOnlyValidation;

	@(task(function* (model) {
		let { validations } = yield model.validate();
		this.showError = !validations.isValid;
		if (!validations.isValid || !model.hasDirtyAttributes) {
			return;
		}

		const settings = this.args.statusPage?.settings;
		// if internal-only is not enabled or it is update save or it is group model save
		if (!settings?.restrict_to_internal_users || !model.isNew || this.isGroupModel) {
			yield this.persistModel(model);
			return;
		}

		const email = (model.email || '').trim();
		const cached = this.prefetchInternalValidationResult;
		const reuseCache = cached && cached.email === email;

		let validation;
		if (reuseCache) {
			validation = {
				allowed: cached.allowed,
				showConfirmation: cached.showConfirmation,
				isAgent: cached.isAgent,
			};
		} else {
			validation = yield this.resolveInternalOnlyEmail(model);
			this.prefetchInternalValidationResult = { email, ...validation };
		}

		if (validation.allowed) {
			yield this.persistModel(model);
		} else if (validation.showConfirmation) {
			this.openProceedDialog(model, validation.isAgent);
		} else {
			this.flashMessages.danger(
				this.intl.t('fs.status_page.subscribers.new.internal_only.external_not_allowed')
			);
		}
	}).drop())
	saveModel;

	/** Saves the subscriber to the API and handles success redirect or error flash (save flow + internal-only confirm). */
	async persistModel(model) {
		try {
			const isNew = model.isNew;
			if (this.isGroupModel && isNew) {
				const typeValue = GROUP_NUMERIC_TYPE_MAP[this.formTypeKey];
				if (typeValue != null) {
					model.set('type', typeValue);
				}
			}
			await model.save({
				adapterOptions: { statusPageId: this.statusPageId },
			});
			this.onSaveSuccess(isNew);
		} catch (error) {
			this.onSaveFailure(error);
		}
	}

	navigateToSubscribersList(extraParams = {}) {
		const params = new URLSearchParams({ active_tab: this.activeTab, ...extraParams });
		navigateToReactRoute(`${this.subscribersListUrl}?${params.toString()}`);
	}

	openProceedDialog(_model, isAgent) {
		const key = isAgent
			? 'fs.status_page.subscribers.new.internal_only.agent_warning'
			: 'fs.status_page.subscribers.new.internal_only.requester_warning';
		this._internalUserConfirmMessage = this.intl.t(key);
		this.showInternalUserConfirmDialog = true;
	}

	@task(function* () {
		const currentStatusPage = this.args.statusPage || getCurrentStatusPage(this.store, this.router);
		if (!currentStatusPage) {
			this.isPageLoaded = true;
			return;
		}
		const statusPageComponents = yield currentStatusPage.components;
		this.serviceComponents = statusPageComponents;

		if (!this.model?.isNew) {
			this._preselectServices(statusPageComponents);
		}

		this.isPageLoaded = true;
	})
	loadStatusPageComponents;

	_flattenServices(components) {
		const services = [];
		const items = components?.toArray?.() ?? (Array.isArray(components) ? components : []);
		items.forEach(c => {
			if (c.typeId === COMPONENT_TYPES.SERVICE) {
				services.push(c);
			} else if (c.typeId === COMPONENT_TYPES.GROUP) {
				services.push(...this._flattenServices(c.components));
			}
		});
		return services;
	}

	_preselectServices(allComponents) {
		const { subscribeAllServices, serviceIds } = this.model;
		const allServiceComponents = this._flattenServices(allComponents);

		const selectedServiceIds = new Set((serviceIds || []).map(Number));
		const areAllServiceIdsSelected =
			allServiceComponents.length > 0 &&
			selectedServiceIds.size === allServiceComponents.length &&
			allServiceComponents.every(s => selectedServiceIds.has(Number(s.id)));

		let selectedServices;
		if (subscribeAllServices || areAllServiceIdsSelected) {
			const selectAllRecord = this.store.peekRecord('status-service', '-1');
			selectedServices = selectAllRecord ? [selectAllRecord, ...allServiceComponents] : allServiceComponents;
		} else {
			selectedServices = allServiceComponents.filter(s => selectedServiceIds.has(Number(s.id)));
		}

		set(this.model, 'subscribedServices', selectedServices);
	}

	onSaveSuccess(wasNew) {
		const actionType = `${this.formTypeKey}_${wasNew ? 'created' : 'updated'}`;
		this.navigateToSubscribersList({ transition_action: actionType });
	}

	onSaveFailure(resp) {
		let errorMessage = this.intl.t('fs.errors.something_went_wrong');
		const validationError = resp.errors?.[0]?.detail;
		if (validationError) {
			const messageKeyBasePath = this.isGroupModel ? 
				'fs.status_page.subscribers.new.group.errors' :
				'fs.status_page.subscribers.new.errors';
			const key = `${messageKeyBasePath}.${validationError.field}.${validationError.code}`;
			if (this.intl.exists(key)) {
				errorMessage = this.intl.t(key);
			}
		}
		this.flashMessages.danger(errorMessage);
	}

	@action
	handleCancel() {
		this.resetModelState();
		this.navigateToSubscribersList();
	}

	@action
	didInsert() {
		this.loadStatusPageComponents.perform();
	}

	@action
	onVerificationToggle(value) {
		set(this.model, 'verificationRequired', value);
	}

	@action
	async onConfirmSaveProceed() {
		this.showInternalUserConfirmDialog = false;
		await this.persistModel(this.model);
	}

	@action
	onCancelSaveProceed() {
		this.showInternalUserConfirmDialog = false;
	}

	get internalUserConfirmMessage() {
		return this._internalUserConfirmMessage;
	}

	@action
	onSelect(_model, _isSelected, selectedServices) {
		const allServicesSelected = selectedServices.some(s => String(s.id) === '-1');

		set(this.model, 'subscribedServices', [...selectedServices]);

		set(this.model, 'subscribeAllServices', allServicesSelected);
		set(
			this.model,
			'serviceIds',
			allServicesSelected ? [] : selectedServices.filter(s => String(s.id) !== '-1').map(s => Number(s.id))
		);
	}

	@action
	didInsertEmptyState(element) {
		this._emptyStateElement = element;
		const addServiceLink = element.querySelector('.add-service-link');
		addServiceLink?.addEventListener('click', this.routeToManageServices);
	}

	@action
	routeToManageServices() {
		transitionToStatusPageRoute(this.router, STATUS_PAGES_ROUTES.MANAGE);
	}

	willDestroy() {
		super.willDestroy(...arguments);
		if (this._emptyStateElement) {
			const addServiceLink = this._emptyStateElement.querySelector('.add-service-link');
			addServiceLink?.removeEventListener('click', this.routeToManageServices);
		}
		this._emptyStateElement = null;
	}

	resetModelState() {
		const model = this.model;
		if (!model) {
			return;
		}
		if (model.isNew) {
			later(() => {
				this.store.unloadRecord(model);
			});
			return;
		}
		model.rollbackAttributes();
	}

	@action
	onStakeholderToggle(newValue) {
		set(this.model, 'isStakeholder', newValue);
		this.model.send('becomeDirty');
	}
}
