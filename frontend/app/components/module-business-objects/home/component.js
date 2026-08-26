import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import EmberObject, { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { reads } from 'macro-decorators';
import { BO_SOLUTION_ARTICLE_LINK } from 'freshservice/constants/business-object-constants';
import { A } from '@ember/array';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { storageFor } from 'ember-local-storage';
import { getStickyTopOffset } from 'freshservice/utils/common';

const HEADER_HEIGHT = 64;
const PAGE_TITLE_HEIGHT = 80;

export default class BusinessObjectsHomeComponent extends Component {
	@service intl;
	@service currentAccount;
	@service store;

	@reads('args.meta') meta;

	@tracked workspace;
	@tracked boArticleLink = BO_SOLUTION_ARTICLE_LINK;
	@tracked activeTab = 2; // By default, show local tab
	@tracked tabs;
	@tracked isLocalWS;
	@tracked deletedCount = 0; // The tab count is set from /meta api call which happens only on route refresh

	@storageFor('custom-object') customObjectStorage;

	// If the old sandbox account is enabled or present, then we treat the feature is not available
	get isGlobalCOEnabled() {
		return !this.currentAccount.hasOrIsOldSandboxAccount;
	}

	get stickyHeaderOffset() {
		let headerOffset = HEADER_HEIGHT;
		let tabOffset = HEADER_HEIGHT + PAGE_TITLE_HEIGHT;

		if (this.currentAccount.hasTempFeature('personalized_onboarding')) {
			headerOffset = getStickyTopOffset(headerOffset);
			tabOffset = getStickyTopOffset(tabOffset);
		}
		
		return {
			headerOffset,
			tabOffset
		}
	}

	get isNonMSPAccount(){
		return !this.currentAccount.hasFeature('msp_plugin');
	}

	get breadcrumbs() {
		return  [
			{
				title: this.intl.t("fs.business_objects.alias_name")
			}
		]
	}

	constructor() {
		super(...arguments);
		this.workspace = this.currentAccount.isSingleWsMode ? this.store.peekAll('workspace').findBy('primary', true) : this.store.peekRecord('workspace', this.currentAccount.currentWorkspaceId);
		this.isLocalWS = this.currentAccount.currentWorkspaceId !== GLOBAL_WORKSPACE_DISPLAY_ID;
		this.customObjectStorage.clear();

		if (this.isLocalWS) {
			// This is the case when the account is not MSP account and is in multi workspace mode only then we show the tabs
			if (this.isGlobalCOEnabled && this.currentAccount.isMultiWorkspaceMode && this.isNonMSPAccount) {
				this.createTabs();
			}
		} else {
			this.activeTab = 1;
		}
	}

	createTabs() {
		this.tabs = A([
			EmberObject.create({ 
				id: 1, 
				name: `${this.intl.t('fs.common.global')} ${this.intl.t('fs.business_objects.alias_name')}`,
				count: this.meta?.global_bo_count
			}),
			EmberObject.create({
				id: 2,
				name: `${this.workspace?.name} ${this.intl.t('fs.business_objects.alias_name')}`,
				count: this.meta?.local_bo_count
			})
		]);
	}

	@action
	onTabChange(tab) {
		this.activeTab = tab;
		// We set this local storage to show the back to workspace link when viewing Global custom object in a local workspace
		if (this.activeTab === 1) {
			this.customObjectStorage.set('workspaceInfo', {
				id: this.workspace.id,
				name: this.workspace.name
			});
		} else {
			this.customObjectStorage.clear();
		}
	}

	@action
	updateLocalBOCount(offset) {
		// The tab count is set from /meta api call which happens only on route refresh
		// We maintain a tracked variable for deletion count and update the tab count accordingly
		this.deletedCount += Math.abs(offset);
		let localWSTab = this.tabs.findBy('id', 2);
		localWSTab.set('count', this.meta?.local_bo_count - this.deletedCount);
	}
}
