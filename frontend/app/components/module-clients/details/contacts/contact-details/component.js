import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { action, set } from '@ember/object';
import { openUrl, deepCloneNestedObjectWithFunctions } from 'freshservice/utils/common';
import { MSP_CLIENT_ID } from 'freshservice/constants/clients/common';
import { FIELD_MAP as KEY_VALUE_MAP } from 'freshservice/constants/clients/contacts';
import { LANGUAGES } from 'freshservice/constants/common/languages';
import { TIME_FORMATS } from 'freshservice/constants/clients/contacts';
import { DEFAULT_CLIENT_ID, CLIENT_STATES } from 'freshservice/constants/clients/common';
import translatePaths from 'freshservice/utils/translate-path-value';
import { generateTicketsForContactQueryHash } from 'freshservice/utils/clients/common';
import { jsonStringify } from 'freshservice/utils/common';
import TimeUtil from 'freshservice/utils/time-util';
import { helpdeskDateFormats } from 'freshservice/constants/date-time';

export default class ClientContactDetailsComponent extends Component {

    mkpPlaceholder = 'contact_sidebar';

    @service store;
    @service intl;
    @service('clients') clientsService;
    @service marketplaceAdapter;
    @service router;
    @service fetch;
    @service currentUser;
    @service flashMessages;
    @service moment;
    @service currentAccount;
    @tracked contact;
    @tracked contactTicketCount;
    @tracked marketplaceApps;
    @tracked showEditModal = false;
    @tracked showConfirmDeactivationModal = false;
    @tracked showOptOutconfirmationModal = false;
    @tracked showForgetUserConfirmationModal = false;
    @tracked showClientChangeModal = false;
    @tracked showMergeContactModal = false;
    @tracked customFields;
    @tracked detailsMap;

    get languageName() {
        return LANGUAGES.find(language => language.code === this.contact?.language)?.name;
    }

    get timeFormatName() {
        return TIME_FORMATS.find(format => format.id === this.contact?.timeFormat)?.value;
    }

    // FOR TASKS ON PAGE LOAD & INITIAL SHIMMER
    get isInitDataLoading() {
        return this.getContactDetails.isRunning || this.getContactFields.isRunning;
    }

    constructor() {
        super(...arguments);
				const contactDetailsConfig = deepCloneNestedObjectWithFunctions(KEY_VALUE_MAP);
				this.detailsMap = translatePaths(contactDetailsConfig, this.intl);
        this.getContactDetails.perform();
        this.getContactTicketsCount.perform();
        this.initializeMarketplaceManager.perform();
    }

    get ticketsPaneTitle() {
        return `${this.intl.t('fs.modules.Tickets')} <span class="ml8">${this.contactTicketCount || '0'}</span>`;
    }

		get customFieldValues() {
				return this.customFields?.reduce((acc, field) => {
						let value = '';
						switch (field.type) {
                case 'custom_checkbox':
                    value = this.intl.t(`fs.common.${this.contact?.customFields?.[field.name] ? 'yes' : 'no'}`);
										break;
                case 'custom_date':
                    value = this.contact?.customFields?.[field.name]
											? TimeUtil.formatDate(
													this.contact.customFields[field.name],
													helpdeskDateFormats[this.currentAccount.dateFormat],
													this.moment
											  ) : '-';
										break;
                case 'custom_url':
                    value = this.contact?.customFields?.[field.name] ? `<a href="${
											this.contact?.customFields?.[field.name]
										}" target="_blank" rel="noopener noreferrer">${
											this.contact?.customFields?.[field.name]
										}</a>`: '-';
										break;
                case "custom_dropdown":
                    value = this.contact?.customFields?.[field.name] &&
											field.choices?.find?.(
												(choice) =>
													choice.name === this.contact.customFields[field.name]
											) ? this.contact.customFields[field.name] : '-';
										break;
                default:
                    value = this.contact?.customFields?.[field.name] || '-';
            }
						acc[field.name] = value; // field name will always be unique for custom fields
						return acc;
				}, {});
		}

    get moreButtonConfig () {
        return [
            {
                id: 'merge',
                show: this.contact?.active && !this.contact?.blocked && this.canManageContacts,
                label: 'fs.common.merge',
                action: () => {
                    this.onMergeContactButtonClick();
                }
            },
            {
                id: 'reactivate',
                show: !this.contact?.active && !this.contact?.blocked && this.canManageContacts && this.args.clientModel?.state !== CLIENT_STATES.inactive,
                label: 'fs.clients.contact.reactivate_contact',
                action: () => {
                    this.reactivateContact.perform();
                }
            },
            {
                id: 'deactivate',
                show: this.contact?.active && !this.contact?.blocked && this.clientsService.canDeleteContact,
                label: 'fs.clients.contact.deactivate_contact',
                action: () => {
                    this.showDeactivateModel();
                }
            },
            {
                id: 'changeClient',
                show: Number(this.args.clientId) === DEFAULT_CLIENT_ID && this.canManageContacts,// should be shown for default Client alone
                label: 'fs.clients.change_client',
                action: () => {
                    this.toggleChangeClientModal(true);
                }
            },
            {
                id: 'opt_out_analytics',
                show: this.canManageContacts && !this.contact?.blocked,
                label: `fs.clients.contact.${this.contact?.analyticsOptIn ? 'opt_out_of_analytics' : 'opt_in_for_analytics'}`,
                action: () => {
                    this.confirmOptOutAnalytics();
                }
            },
            {
                id: 'forget_user',
                show: this.clientsService.canDeleteContact,
                label: 'fs.clients.contact.forget_user',
                action: () => {
                    this.openForgetUserConfirmation();
                }
            }
        ]
    }

    get canShowSendActivation() {
        return !this.contact?.hasLoggedIn && this.contact?.primaryEmail && this.contact?.active && !this.contact?.blocked && this.clientsService.canManageContacts && this.args.clientModel?.state !== CLIENT_STATES.inactive;
    }

    @task(function* () {
        try {
            this.contact = yield this.store.findRecord(
                'requester',
                this.args.contactId,
                {
                    adapterOptions: {
                        clientId: this.args.clientId,
                    },
                }
            );
            if(this.contact.departmentId) {
            // Fetching the department record for the contact if not present for marketplace data api
                yield this.store.findRecord('department', this.contact.departmentId.id, { reload: false, adapterOptions: {clientId: this.args.clientId }});
            }
            this.getContactFields.perform();
            this.args.toggleSidebar?.(true);
            this.redirectToContactsListIfAgent();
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
    }) getContactDetails;

    @task(function* () {
        try {
            const contactField = yield this.store.findAll('requester_field');
            this.customFields = contactField.filter((field) => field.type?.startsWith('custom_'));
						const additionalFieldsPositionsMap = contactField.reduce((acc, field) => {
              if(field.user_field_group_api_name === 'additional_information') {
                acc[field['name']] = field.position;
              }
              return acc;
            }, {});
            let additionalFields = this.detailsMap.additional.map((field) => {
              if(additionalFieldsPositionsMap[field.key] !== undefined) {
                field.position = additionalFieldsPositionsMap[field.key];
              }
							return field;
            });
						additionalFields = additionalFields.concat(this.customFields || []);
            additionalFields.sort((a, b) => a.position - b.position);
            set(this.detailsMap, 'additional', additionalFields);
        } catch (err) {
            this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
        }
    }) getContactFields;

    @task(function* () {
        try {
            let response = yield this.contact.toggleOptOutAnalytics();
            this.contact.set('analyticsOptIn', response.analytics_opt_in);
            this.showOptOutconfirmationModal = false;
            this.flashMessages.success(this.intl.t(`fs.clients.flash_message.${response.analytics_opt_in ? 'user_opted_in_success' : 'user_opted_out_success'}`));
        } catch (err) {
            this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
        }
    }) toggleOptOutAnalytics;

    @task(function* () {
        try {
            yield this.contact.forgetUser();
            this.showForgetUserConfirmationModal = false;
            this.flashMessages.info(this.intl.t('fs.clients.flash_message.forget_success'));
            this.args.backCallback?.();
            this.router.transitionTo({
                queryParams: {
                    selected_item: null
                }
            });
        } catch (err) {
            this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
        }
    }) forgetUser;

    @task(function* () {
        const queryHash = generateTicketsForContactQueryHash({
            contactId: this.args.contactId,
            workspaceId: this.args.clientId,
        });
        const result = yield this.store.query('ticket', {
            only: 'count',
            query_hash: jsonStringify(queryHash),
            workspace_id: this.args.clientId
        });
        this.contactTicketCount = result?.meta?.count || 0;
    }) getContactTicketsCount;

    @(task(function * () {
        yield this.marketplaceAdapter.initializeMarketplaceManager({
                page: 'contact',
                context: this.args.contactId
            });
        this.marketplaceApps = yield this.marketplaceAdapter.getApps({location: this.mkpPlaceholder});
        if(this.marketplaceApps.length) {
            this.args.toggleSidebar?.(true);
        }
    })) initializeMarketplaceManager;

	get canShowConvertToAgent() {
		return this.canManageContacts && this.contact?.active && this.contact?.primaryEmail && this.args.clientId == MSP_CLIENT_ID;
	}

    get canShowTickets() {
        return this.currentUser.hasAbility('manage_tickets');
    }

    get canManageContacts() {
		return this.clientsService.canManageContacts && CLIENT_STATES[this.args.clientModel?.state] === 'active';
	}

	redirectToContactsListIfAgent() {
		if (this.contact?.isAgent) {
			const redirectURL = this.router.urlFor(
				'clients.show',
				this.args.clientId,
				{ queryParams: { current_tab: 'contacts', selected_item: null } }
			);
			openUrl(redirectURL);
		}
	}

    @action
    showEditContactModal() {
        this.showEditModal = true;
    }

    @action
    showDeactivateModel () {
        this.showConfirmDeactivationModal = true;
    }

    @action
    onModelClose() {
        this.showEditModal = false;
        this.showMergeContactModal = false;
        this.showConfirmDeactivationModal = false;
    }

    @task(function* () {
        yield fetch(`/activations/${this.contact.id}/send_invite`, {
            method: 'PUT',
            headers: {
                'Accept': 'text/javascript',
                'Content-Type': 'application/json',
                'X-CSRF-Token': this.currentAccount.getCsrfToken()
            },
        }).then((response) => {
            if (!response.ok) {
                this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
                return;
            }
            this.flashMessages.success(this.intl.t('fs.common.activation_email_sent'));
            return response.text();
        });
    }) sendVerificationEmail;

    @task(function* () {
        try {
            const data = yield this.fetch.request(`requesters/unblock_multiple`, {
                method: 'POST',
                body: { ids: this.contact.id },
            });
            if(data?.success?.length > 0) {
                yield this.store.pushPayload({
                    'requester': {
                        id: this.contact.id,
                        blocked: false
                    }
                });
                this.flashMessages.success(this.intl.t('fs.clients.flash_message.single_contact_unblocked'));
            }
        }
        catch(err) {
			this.handleFailureResponse(err);
        }
    }) unblockContact;

    handleFailureResponse(errorMessage) {
        if(errorMessage.code === 'access_denied') {
            this.flashMessages.danger(this.intl.t('fs.clients.flash_message.single_contact_unblocked_fail'));
        } else {
            this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
        }
    }

    @task(function* () {
        yield this.fetch.request(`requesters/${this.contact.id}`, {
            method: 'DELETE'
        }).then(() => {
            this.flashMessages.success(this.intl.t('fs.clients.flash_message.contact_deactivated'));
            this.contact.set('active', false);
            this.closeDeactivationModel();
        }).catch(() => {
            this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
        });
    }) deactivateContact;

    @task(function* () {
        yield this.fetch.request(`requesters/${this.contact.id}/reactivate`, {
            method: 'PUT'
        }).then(() => {
            this.flashMessages.success(this.intl.t('fs.clients.flash_message.contact_activated'));
            this.contact.set('active', true);
        }).catch(() => {
            this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
        });
    }) reactivateContact;

    @action
    confirmDeactivation() {
        this.deactivateContact.perform();
    }

    @action
    closeDeactivationModel() {
        this.showConfirmDeactivationModal = false;
    }

    @action
    confirmOptOutAnalytics() {
        if (this.contact?.analyticsOptIn) {
            this.showOptOutconfirmationModal = true;
            return;
        }
        this.toggleOptOutAnalytics.perform();
    }

    @action
    openForgetUserConfirmation() {
        this.showForgetUserConfirmationModal = true;
    }

    willDestroy() {
        super.willDestroy(...arguments);
        this.args.toggleSidebar?.(false)
    }

    @action
    toggleChangeClientModal(value) {
        this.showClientChangeModal = value;
    }

    @action
    onMergeContactButtonClick() {
        this.showMergeContactModal = true;
    }
}
