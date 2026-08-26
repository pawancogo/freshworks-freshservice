import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { DEFAULT_CLIENT_ID, MSP_CLIENT_ID, CLIENT_STATES } from 'freshservice/constants/clients/common';
import { handleFormFailure } from 'freshservice/utils/clients/common';

export default class ModuleClientsDetailsQuickActionsComponent extends Component {
	@service intl;
  @service router;
  @service flashMessages;
	@service('clients') clientsService;
  @service('keyboard-shortcuts.client-details') clientDetailsShortcutsService;
  
  clientStates = CLIENT_STATES;
  @tracked showConfirmDeactivationModal = false;
  @tracked showConfirmDeleteModal = false;
  @tracked showError = true;
  @tracked clientName = '';
  @tracked checkClientNameValidation = false;
  @tracked showDefaultPortalError = false;

  get showMoreOptions() { 
    return this.args.model?.id && this.moreOptions.find(option => option.show);
  }

  get portalDeletionWarning() {
    let portal = this.args.model?.portal;
    return portal && !portal.mainPortal && portal.workspacesCount === 1 ? this.intl.t('fs.clients.flash_message.portal_deletion_warning', { portal_name: portal.name, portal_url: portal.portalUrl }) : '';
  }

  get moreOptions() {
    return [
      {
        id: 'deactivate',
        label: 'fs.common.deactivate',
        show: this.args.model?.state === CLIENT_STATES.active && +this.args.model?.id !== DEFAULT_CLIENT_ID && +this.args.model?.id !== MSP_CLIENT_ID,
        action:(dropdown) => {
          dropdown.actions.close();
          this.updateClientState.perform(CLIENT_STATES.inactive, true)
        }
      },
      {
        id: 'reactivate',
        label: 'fs.common.reactivate',
        show: this.args.model?.state === CLIENT_STATES.inactive && +this.args.model?.id !== DEFAULT_CLIENT_ID && +this.args.model?.id !== MSP_CLIENT_ID,
        action:(dropdown) => {
          dropdown.actions.close();
          this.updateClientState.perform(CLIENT_STATES.active);
        }
      },
      {
        id: 'delete',
        label: 'fs.common.delete',
        show: this.args.model?.state === CLIENT_STATES.inactive && +this.args.model?.id !== DEFAULT_CLIENT_ID && +this.args.model?.id !== MSP_CLIENT_ID,
        action:(dropdown) => {
          dropdown.actions.close();
          this.updateClientState.perform(CLIENT_STATES.archived, true)
        }
      }
    ]
  }

  @task(function* (workspaceState, showConfirmModal = false) {
    if (showConfirmModal) {
      if(workspaceState === CLIENT_STATES.inactive)
        this.showConfirmDeactivationModal = true;
      if(workspaceState === CLIENT_STATES.archived)
        this.showConfirmDeleteModal = true;
      return;
    }
    let client = this.args.model;
    try {
      this.checkClientNameValidation = true;
      if (this.showError && workspaceState === CLIENT_STATES.archived) {
        return;
      }
      client.set('state', workspaceState);
      yield client.save();
      this.showConfirmDeactivationModal = false;
      if (workspaceState === CLIENT_STATES.archived) {
        this.flashMessages.success(
					this.intl.t('fs.clients.flash_message.deletion_success', {
						module: this.intl.t("fs.modules.client")
					})
				);
        this.router.transitionTo('clients.view');
        return;
      }
      const messageKey = workspaceState === CLIENT_STATES.active ? 'activation_success' : 'deactivation_success'
      this.flashMessages.success(
        this.intl.t(`fs.clients.flash_message.${messageKey}`, {
          module: this.intl.t("fs.modules.client")
        })
      );
      this.forgetModalClose();
    } catch (err) {
      let error = err?.errors?.[0];
      if ( error?.detail?.code == 'dedicated_default_portal_cannot_be_deleted') {
        this.showDefaultPortalError = true;
        client.rollbackAttributes();
        return;
      } else {
        handleFormFailure(this.flashMessages, this.intl, err);
      }
      client.rollbackAttributes();
      this.showConfirmDeactivationModal = false;
    }
  }) updateClientState;

  @action
  forgetModalClose() { 
    this.showConfirmDeleteModal = false;
    this.checkClientNameValidation = false;
    this.showError = true;
    this.showDefaultPortalError = false;
    this.clientName = '';
  }

  @action
  updateClientName(obj, propertyName, value) {
    this.showError = true;
    this.clientName = value;
    if (this.clientName === this.args.model?.name) {
      this.showError = false;
    }
  }

  @action
  navigateClient(navigateToId) {
    this.router.transitionTo('clients.show', navigateToId, {
      queryParams: {
        current_tab: 'details',
        selected_item: null,
      }
    });
  }

  getAdjacentItems(resp) {
    return {
      nextItem: resp.next_workspace,
      previousItem: resp.previous_workspace
    };
  }
}
