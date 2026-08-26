import ModuleTicketDetailsShowComponent from 'freshservice/components/module-tickets/details/component';
import { inject as service } from "@ember/service";
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';

import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class MSPModuleTicketDetailsShow extends ModuleTicketDetailsShowComponent {
  @tracked isAdvancedTimeEntryLoading = true;
  @service('msp.time-entries') mspTimeEntries;

  @extendForMSP(EXTENSION_TYPE.CHILD)
  get showAdvancedTimeTracking() {
    return true;
  }

  @action
  advancedTimeEntryLoadedCB() {
    this.isAdvancedTimeEntryLoading = false;
  }

  // update parent workable status and autoStartTimer state to refresh react advanced time entry widget
  @action
  syncWorkableStatusAndAutoTimer() {
    this.syncWorkableStatus();
		this.childReferences.advancedTimeEntryWidget?.updateAutoStartTimerState();
  }

  @action
  syncWorkableStatus() {
    this.childReferences.advancedTimeEntryWidget?.syncWorkableStatus();
  }
}
