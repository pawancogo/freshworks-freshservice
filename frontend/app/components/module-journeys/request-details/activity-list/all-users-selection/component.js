import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';
import { tracked } from '@glimmer/tracking';
import { API_URLS } from 'freshservice/constants/workspace/common';
import { calculateDropdownField } from 'freshservice/utils/common';

export default class AllUsersSelectionComponent extends Component {
  @service intl;
  @service flashMessages;
  @service store;
  @service fetch;

  @tracked selectedUser; // This is the dropdown model object which is used to display the selected user in the dropdown
  @reads('args.selectedAssignee') selectedAssignee;

  @tracked showGuestUserReassignConfirmation = false;

  get requesterSearchUrl() {
    return API_URLS.SEARCH_REQUESTER_URL;
  }

  get showCaretIcon() {
    return !this.args.showAsButton && !this.args.disableSelection;
  }

  constructor() {
    super(...arguments);
    this.setSelectedUser();
  }

  @action
  setSelectedUser() {
    // When the assignee is changed, we fetch the user model from the store and set the selected user
    // This model sometimes doesnt have email so we use the primaryEmail
    if (this.selectedAssignee) {
      this.selectedUser = {
        ...this.selectedAssignee,
        displayName: this.selectedAssignee.displayName || this.selectedAssignee.value,
        email: this.selectedAssignee.email || this.selectedAssignee.primaryEmail
      }
    } else {
      this.selectedUser = null;
    }
  }

  @action
  checkIfGuestUserAndReassign(dropdown, context, propertyName, user) {
    dropdown?.actions?.close();
    if (!this.args.showAsButton && this.selectedAssignee?.isGuestUser) {
      this.showGuestUserReassignConfirmation = true;
      this.selectCallbackMeta = { user };
    } else {
      // Invoke manual override confirmation
      this.selectCallbackMeta = { user };
      this.onUsersSelect(user);
    }
  }

  @action
  onUsersSelect(user, manualOverride = false) {
    this.selectedUser = {
      ...user,
      displayName: user.value,
      primaryEmail: user.email
    }
    this.args.assignActivity(this.selectedUser, manualOverride); // manualOverride is true for manual override
  }
  
  @action
  revertSelectedUser() {
    if (this.args.revertSelection) {
      this.setSelectedUser();
    }
  }

  @action
  resetSelectedUser() {
    if (this.args.showAsButton) {
      this.selectedUser = null;
    }
  }

  @action
	calculatePosition(trigger, content) {
		return calculateDropdownField(trigger, content, this.isRtl, 20);
	}

  @action
  onConfirmGuestUserReassign() {
    this.showGuestUserReassignConfirmation = false;
    const { user } = this.selectCallbackMeta;
    this.onUsersSelect(user, true); // Manual override is true for guest user reassignment
  }

  @action
  closeConfirmation() {
    this.showGuestUserReassignConfirmation = false;
    this.selectCallbackMeta = null;
  }

  @action
  onConfirmManualOverride() {
    const { user } = this.selectCallbackMeta;
    this.onUsersSelect(user, true);
  }
}

