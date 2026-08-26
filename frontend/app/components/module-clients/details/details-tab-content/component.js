import TrackRenderTime from 'freshservice/components/track-render-time/component';
import { DEFAULT_WIDGET_GRID_OPTIONS } from 'freshservice/constants/clients/grid-options';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { CLIENT_FORM_FIELD_SECTIONS } from 'freshservice/constants/clients/common';

import autoImportGridstack from 'freshservice/utils/dynamic-auto-imports/gridstack';

export default class ClientDetailsTabPaneComponent extends TrackRenderTime {
	@service('clients') clientsService;

  @service store;
  @tracked isGridstackImported = false;
  gridOptions = DEFAULT_WIDGET_GRID_OPTIONS;
  constructor() {
    super(...arguments);

    this.importGridstack();
  }

  @action
  importGridstack() {
    if (!this.isGridstackImported) {
      autoImportGridstack().then((modules) => {
        window.gridstackInstance = modules[0];
        this.isGridstackImported = true
      });
    }
  }

  get nameForTrackingRenderTime()  {
    return 'client_details_tab';
  }

  get clientModel() {
    return this.args.model;
  }

  get isLoading() {
    return this.clientModel.isLoading;
  }

  get primaryLocation() {
    const metadata = this.clientModel.metadata;
    return metadata?.location;
  }

  get primaryStrategy() {
    return this.clientModel.metadata;
  }
  
  get portalInfo() {
    return this.clientModel.portal;
  }

  get canShowDescription() {
    return !!this.clientModel.description && !this.isLoading;
  }

  get customFormFields() {
    const formFields = this.store.peekAll('workspaceFormField');
		return formFields
			.filter((field) => {
				return field.parent_of === CLIENT_FORM_FIELD_SECTIONS.CLIENT && field.custom;
			})
			.toArray() ?? [];
  }

  willDestroy() {
    super.willDestroy(...arguments);
		window.gridstackInstance = null;
	}
}