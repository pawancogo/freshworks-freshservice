import Component from '@ember/component';
import { task } from 'ember-concurrency';
import {inject as service} from '@ember/service';
import {
	computed,
	get,
	set,
	getProperties,
	setProperties
} from '@ember/object';
import { and } from '@ember/object/computed';
import { DEFAULT_PAGE, PER_PAGE, BO_SOLUTION_ARTICLE_LINK } from 'freshservice/constants/business-object-constants';
import { storageFor } from 'ember-local-storage';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

export default Component.extend({
	fetch: service(),
	intl:  service(),
	store: service(),
	router: service(),
	infinity: service(),
	currentAccount: service(),
	currentUser: service(),
	customObjectStorage: storageFor('custom-object'),

	currentModel: null,
	showErrors: false,
	boArticleLink: BO_SOLUTION_ARTICLE_LINK,
	showDeleteModal: false,
	boToDelete: null,
	globalCOBaseUrl: `/ws/${GLOBAL_WORKSPACE_DISPLAY_ID}/a/admin/custom_objects/`,

	// Lifecycle methods
	init() {
		this._super(...arguments);
		this.loadBusinessObjectModel.perform();
		let { currentAccount } = getProperties(this, 'currentAccount');
		set(this, 'editDisabled', !(currentAccount.hasFeature('business_object')));
		set(this, 'subflowEnabled', currentAccount.hasTempFeature('er_subflows'));
	},

	hasErrors: computed('showErrors', function() {
		return get(this, 'showErrors');
	}),

	/**
	 * Check if the current user has access to edit the global business object
	 */
	hasGlobalBOEditAccess: computed('currentAccount.hasOrIsOldSandboxAccount', 'currentUser.{isPlayGod,userData.privileged_workspaces}', function() {
		if (!this.currentAccount.hasOrIsOldSandboxAccount) {
			if (this.currentUser.isPlayGod) return true;
			const privilegedWorkspaces = this.currentUser.userData.privileged_workspaces;
			return privilegedWorkspaces?.manage_dispatch_rules?.includes(GLOBAL_WORKSPACE_DISPLAY_ID);
		}
		return false;
	}),

	/**
	 * Check if the current Business Object is global but is viewed in a local workspace (via tab layout)
	 */
	globalBoFromLocalWS: and('isCurrentWSLocal', 'isGlobal'),

	// Disable delete if the feature is not enabled or if the user is viewing Global custom object in a local workspace
	disableDelete: computed('editDisabled', 'currentAccount.hasOrIsOldSandboxAccount', 'globalBoFromLocalWS', function() {
		if (this.editDisabled) {
			return true;
		}
		if (this.globalBoFromLocalWS) {
			return !this.currentAccount.hasOrIsOldSandboxAccount;
		}
		return false;
	}),

	// Load Business Object inside the Infinity model to support fetching business objects during infinite scrolling
	loadBusinessObjectModel: task(function* () {
		let boModel = yield get(this, 'infinity').model(
			'business-object', {
				perPage: PER_PAGE,
				startingPage: DEFAULT_PAGE,
				isGlobal: this.isGlobal
			});
		set(this, 'model', boModel);
	}).drop(),

	saveBusinessEntity: task(function* (){
		let { validations } = yield this.currentModel.validate();

		if(validations.isValid) {
			set(this, 'showErrors', false)
			this.currentModel.save()
				.then((businessObject) => {
					// When a new business object is created, but the current active tab is global
					// we dont need to show back to WS link in show page
					if (this.globalBoFromLocalWS) {
						this.customObjectStorage.clear();
					}
					get(this, 'router').transitionTo('admin.business_objects.show', businessObject.id);
				})
				.catch((e) => {
					if(e.errors.length) {
						e.errors.forEach(error => {
							if(error.code) {
								let translation = (error.code === 'duplicate_value') ? 'fs.validation.duplicate_value' : `fs.business_objects.errors.${error.code}`;

								get(this, 'flashMessages').danger(`${get(this, 'intl').t(`fs.this`)} ${error.field} ${get(this, 'intl').t(translation)}`);
							} else if (error.detail?.code) {
								get(this, 'flashMessages').danger(error.detail.message);
							}
						})
					} else {
						get(this, 'flashMessages').danger(get(this, 'intl').t('fs.errors.something_went_wrong'));
					}
				})
		} else {
			set(this, 'showErrors', true)
		}

	}).drop(),

	actions: {
		// Load more business objects while infinite scrolling
		loadMoreObjects(businessObjects) {
			if(businessObjects !== undefined) {
				businessObjects._totalPages = Math.ceil(businessObjects.meta.count/businessObjects.meta.per_page);
				this.infinity.infinityLoad(businessObjects);
			}
		},
		saveBusinessObject: function() {
			this.saveBusinessEntity.perform();
		},
		openCreateBOModal: function() {
			setProperties(this, {
				'showErrors': false,
				'currentModel': this.store.createRecord('business-object'),
				'createBOToggle': true
			})
		},
		openDeleteBOModal(bo) {
			setProperties(this, {
				'boToDelete': bo,
				'showDeleteModal': true
			})
		},
		closeDeleteModal() {
			this.flashMessages.success(this.intl.t('fs.business_objects.delete_success'));
			setProperties(this, {
				'showDeleteModal': false
			});
			this.model.removeObject(this.boToDelete);
			// Update the count of business objects in the tab header
			if (!this.currentAccount.hasOrIsOldSandboxAccount && this.currentAccount.isMultiWorkspaceMode) {
				this.updateLocalBOCount && this.updateLocalBOCount(-1);
			}
		}
	}
});
