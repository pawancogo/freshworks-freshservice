import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { task, timeout } from 'ember-concurrency';
import { action } from '@ember/object';
import { reads } from 'macro-decorators';
import { guidFor } from '@ember/object/internals';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { DEBOUNCE_MS, WORKSPACE_SEARCH_CONFIG } from 'freshservice/msp/constants/common/service-request/detail/client-field';
import { MarketplaceConstants } from 'freshservice/constants/marketplace-util';

export default class WorkspaceSelectFieldComponent extends Component {
	@service fetch;
	@service intl;
	@service store;
	@service srForm;
	@service marketplaceAdapter;

	@reads('args.schema') schema;
	@reads('args.schema.fieldOptions.serviceItem') serviceItem;
	@reads('args.model') model;
	@reads('schema.name') propertyName;
	@reads('schema.placeholder') placeholder;
	@reads('args.formScope.showErrorMessage') showErrorMessage;

	elementId = guidFor(this);
	propNameForValidation = 'workspaceId';

	get isInvalid() {
		return this.showErrorMessage && this.model.get(`validations.attrs.${this.propNameForValidation}.isInvalid`);
	}

	get workspaceOptions() {
		return this.schema?.fieldOptions?.initialChoices || [];
	}

	get isMarketplaceInitializedForSR() {
		return this.marketplaceAdapter.isMarketplaceScriptInitialized;
	}

	@action
	onChange(selectedWorkspace) {
		if(this.isMarketplaceInitializedForSR) {
			this.marketplaceAdapter.publishEvent?.({ type: MarketplaceConstants.eventMap['newSR']['workspaceId'], data: { oldWorkspaceId: this.model.get('workspaceId'), newWorkspaceId: selectedWorkspace.id } });
		}
		if(selectedWorkspace) {
			this.model.set('workspace', this.store.peekRecord('workspace', selectedWorkspace.id));
			this.model.set('workspaceId', selectedWorkspace.id);
		}

		this.schema.fieldOptions.onChange?.(selectedWorkspace);
		this.args.onFieldChange?.(this.model, 'workspaceId', selectedWorkspace);
	}

	@(task(function* (searchTerm) {
		if (!searchTerm || searchTerm.length < 2) {
			return this.workspaceOptions;
		}

		yield timeout(DEBOUNCE_MS);
		const itemId = this.serviceItem?.id;
		const applicableToWorkspaceIds = this.serviceItem?.applicableToWorkspaceIds || [];

		// Check if GLOBAL workspace is included
		const hasGlobalWorkspace = applicableToWorkspaceIds.includes(GLOBAL_WORKSPACE_DISPLAY_ID);

		// Select appropriate search configuration
		const link = WORKSPACE_SEARCH_CONFIG.getLink(itemId, hasGlobalWorkspace, searchTerm);

		const response = yield this.fetch.request(link);
		return response[WORKSPACE_SEARCH_CONFIG.targetPath] || [];
	}).restartable()) searchWorkspaces;
}
