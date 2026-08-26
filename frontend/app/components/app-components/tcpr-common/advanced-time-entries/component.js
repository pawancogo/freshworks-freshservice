import Component from '@glimmer/component';
import { action } from '@ember/object';
import { pluralize } from 'ember-inflector';
import { tracked } from '@glimmer/tracking';
import { getOwner } from '@ember/application';
import { inject as service } from "@ember/service";
import { REACT_COMPONENTS_MAP, LIFECYCLE_EVENTS } from 'freshservice/constants/react/render-component-map';
import { TIME_ENTRY, WIDGET_ID_BY_NAME } from 'freshservice/constants/widgets-sidebar/tickets/details';

export default class AppComponentsTcprCommonAdvancedTimeEntriesComponent extends Component {
  @service('msp.time-entries') mspTimeEntries;

  @tracked isComponentLoading = true;
  @tracked messagePort;

  get timeEntriesWidgetId() {
    return WIDGET_ID_BY_NAME[TIME_ENTRY];
  }

  get workableType() {
    return pluralize(this.args.module);
  }

  get workableId() {
    return this.args.model.displayId;
  }

  get clientId() {
    return this.args.model.workspaceId;
  }

  get autoStartTimer() {
    return this.args.model.autoStartTimer;
  }

  get workableStatus() {
    return this.args.model.status;
  }

  get workableStatusName() {
    return this.args.model.currentStatusName;
  }

  get reactWidgetComponentMap() {
    return REACT_COMPONENTS_MAP['time_entries_widget'];
  }

  get permissions() {
    return this.mspTimeEntries.getTimeEntryPermissions(this.args.permissions, this.args.model);
  }

  constructor() {
    super(...arguments);
    this.setChildReference();
    this.setupParentKbShortcutsContext();
  }

  setupParentKbShortcutsContext() {
    const serviceName = (this.workableType === 'tickets') ? 'ticket-details' : 'pcr-details';
    let shortcutsService = getOwner(this).lookup(`service:keyboard-shortcuts.${serviceName}`);

    shortcutsService.context = {
      openAddTimeForm: (modalTriggerId) => this.openAdvancedTimeEntryForm(modalTriggerId),
      // closeAddTimeForm: () => this.closeCallback() - TODO: implement this for shortcut escape
    };
    // Note: shortcutsService.resetContext() --> will be invoked in the parent module component in its willDestroy() hook
  }

  @action
	setChildReference() {
		if (this.args?.setReferenceToParent) {
			this.args?.setReferenceToParent(this);
		}
	}

  @action
  openAdvancedTimeEntryForm() {
    this.messagePort?.postMessage({ action: 'triggerAddTimeEntry' });
  }

  @action
  syncWorkableStatus() {
    this.messagePort?.postMessage({ action: 'syncWorkableStatus', payload: { 
      workableStatus: this.workableStatus,
      workableStatusName: this.workableStatusName
    }});
  }

  @action
  updateAutoStartTimerState() {
    this.messagePort?.postMessage({ action: 'syncAutoStartTimerState', payload: { 
      autoStartTimer: this.autoStartTimer
    }});
  }

  @action
  updateReactTimeEntryLoadingState() {
    document.getElementById(this.reactWidgetComponentMap.selectorId).style.display = 'none';
  }

  @action
  eventLifecycleCallback(message, messagePort) {
    const action = message?.action;
    if (action === LIFECYCLE_EVENTS.componentMounted) {
      this.messagePort = messagePort;
      this.isComponentLoading = false;
      document.getElementById(this.reactWidgetComponentMap.selectorId).style.display = 'block';
    }
    if (action === LIFECYCLE_EVENTS.componentFullyLoaded) {
      this.args.componentFullyLoadedCB?.();
    }
  }
}
