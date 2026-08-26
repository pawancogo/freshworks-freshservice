import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { handleFormFailure } from 'freshservice/utils/clients/common';
import { buildFBAutocompleteSchema } from 'freshservice/utils/form-field-utils/autocomplete-field-config';
import { ERROR_CODES } from 'freshservice/constants/clients/contacts';
import { later } from '@ember/runloop';

export default class ChangeClienttForm extends Component {
    @service flashMessages;
    @service intl;
    @service fetch;
    @service router;
    @tracked workspace = this.args.clientModel;
    @tracked submitDisabled = true;
    @tracked showReassignTicketsMessage = false;

    formScope = {
        update: this.updateClient.bind(this),
    };

    @action
    onModelClose() {
        this.args.onModelClose?.();
        this.showReassignTicketsMessage = false;
        this.submitDisabled = false;
    }

    @action
    updateClient(model, propertyName, value) {
        this.showReassignTicketsMessage = false;
        this.submitDisabled = false;
        this.workspace = value;
    }

    get workspaceFieldConfig() {
      const field = {
        name: 'workspace',
        required: true,
        placeholder: this.intl.t('fs.common.placeholders.workspace'),
        label: this.intl.t('fs.common.workspace'),
        isWorkspaceField: true,
        model: this.args.model,
        showLabel: true,
        editable: true,
        fieldOptions: {
            selectedOption: this.args.clientModel,
        },
        additionalParams: {
            state: 'active'
        }
      }
      return buildFBAutocompleteSchema({field})
    }
 
    @action
    async submitAction() {
        try {
            this.showReassignTicketsMessage = false;
            let payload = { 
                target_workspace_id: this.workspace?.id,
                belongs_to_workspace_ids: this.args.model?.belongsToWorkspaceIds
            }
            await this.args.model.changeClient(payload);
            this.onModelClose();
            this.flashMessages.success(this.intl.t('fs.clients.contact.change_client_success'));
            // Resetting query params manually since on route navigation old client's query params are not cleared
            // resetController is not getting triggered on route if we change transition to another client page direction from this client page
            // since the contact is now moved to another client the url is not a valid one now so clear current clients query params and navigating to new client  contact page
            this.router.transitionTo({
                queryParams: {
                    current_tab: null,
                    selected_item: null,
                    per_page: null,
                    page: null,
                    order_by: null,
                    order_type: null,
                    state: null,
                }
            });
            later(() => {
                this.router.transitionTo('clients.show', this.workspace?.id, {
                    queryParams: {
                        current_tab: 'contacts',
                        state: 'all',
                        selected_item: this.args.model?.id
                    }
                });
            }, 0);
        } catch (err) {
            if (err?.errors && err.errors.find((error) => error.code === ERROR_CODES.CONTACTS_WITH_TICKETS_REASSIGN_NOT_ALLOWED || error.detail?.code === ERROR_CODES.CONTACTS_WITH_TICKETS_REASSIGN_NOT_ALLOWED)) {
                this.showReassignTicketsMessage = true;
                this.submitDisabled = true;
                return;
            }
            handleFormFailure(this.flashMessages, this.intl, err);
        }
    }
}
