import Component from '@ember/component';
import {
	computed,
	get,
	set,
	setProperties,
} from '@ember/object';
import { task } from 'ember-concurrency';
import {inject as service} from '@ember/service';
import { FIELDS_LIMIT } from 'freshservice/constants/business-object-constants';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';
import { storageFor } from 'ember-local-storage';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

export default Component.extend({
	fetch: service(),
	router: service(),
	store: service(),
	intl:service(),
	currentAccount: service(),
	currentUser: service(),
	customObjectStorage: storageFor('custom-object'),

	toggleCreateModal: false,
	currentFragment: null,
	dropdownFields: null,
	isEdit: false,
	currentModel: null,
	refreshObjectRecords: false,
	deleteObjectRecords: false,
	showErrors: false,
	wsUrlPrefix: workspaceUrlPrefix(),
	showDeleteModal: false,
	workspaceInfo: null,

	// Lifecycle methods

	init() {
		this._super(...arguments);
		if(this.model.fields) {
			this.fetchDropdownFields.perform();
		}
		// Feature check
		let hasGlobalCOFeature = !this.currentAccount.hasOrIsOldSandboxAccount;
		let hasBusinessObjectFeature = this.currentAccount.hasFeature('business_object');
		// Privilege check for global workspace
		let privilegedWorkspace = this.currentUser.userData.privileged_workspaces;
		let hasGlobalSettingsAccess = privilegedWorkspace?.manage_dispatch_rules?.includes(GLOBAL_WORKSPACE_DISPLAY_ID) || this.currentUser.isPlayGod;

		// Disable edit if the feature is not enabled or if the user is viewing Global custom object in a local workspace
		// Show back to workspace button if the user is viewing Global custom object in a local workspace
		if (this.customObjectStorage.get('workspaceInfo') && hasBusinessObjectFeature) {
			set(this, 'workspaceInfo', this.customObjectStorage.get('workspaceInfo'));
			set(this, 'editDisabled', hasGlobalCOFeature && !hasGlobalSettingsAccess);
		} else {
			set(this, 'editDisabled', !(hasBusinessObjectFeature));
		}
	},

	willDestroyElement(){
		this._super(...arguments);
		get(this, 'model').rollbackAttributes();
	},

	addFieldDisabled: computed('model.fields.@each', function() {
		let visibleFields = this.model.fields.filter(field => (!field.deleted))
		return visibleFields.length === FIELDS_LIMIT;
	}),

	// This computed function checks for 'removed' attribute in the field, to display the message in the UI
	// saying the field is referenced in business object but removed from the product elsewhere
	isRemovedFieldPresent: computed('model.fields.@each.deleted',function() {
		let removedFields = this.model.fields.filter(field => (field.visible && field.removed))
		return removedFields.length > 0;
	}),


	// Check to display only the visible fields, since even if the field is deleted
	// in UI, only it's 'visible' attribute is changed but the field is not removed
	isVisibleFieldsPresent: computed('model.fields.@each', function() {
		let visibleFields = this.model.fields.filter(field => (field.visible));
		return visibleFields < 1;
	}),

	fetchDropdownFields: task(function* () {
		let options = {
			method: 'GET'
		}
		let fields = yield get(this, 'fetch').request(`${this.wsUrlPrefix}custom_objects/list_fields`, options);
		set(this, 'dropdownFields', fields);

	}).drop(),

	saveBusinessEntity: task(function* (){
		let { validations } = yield this.currentModel.validate();

		if(validations.isValid) {
			set(this, 'model.title', this.currentModel.title);
			set(this, 'model.description', this.currentModel.description);
			this.model.save()
				.then(() => {
					setProperties(this, {
						'currentModel': null,
						'editBOToggle': false
					});
				})
				.catch((e) => {
					if(e.errors?.length) {
						const error = e.errors[0];
						if(error.code) {
							let translation = (error.code === 'duplicate_value') ? 'fs.validation.duplicate_value' : `fs.business_objects.errors.${error.code}`;
							get(this, 'flashMessages').danger(`${get(this, 'intl').t(`fs.this`)} ${error.field} ${get(this, 'intl').t(translation)}`);
						} else if (error.detail?.code) {
							get(this, 'flashMessages').danger(error.detail.message);
						}
					} else {
						get(this, 'flashMessages').danger(get(this, 'intl').t('fs.errors.something_went_wrong'));
					}
				});
				set(this, 'showErrors', false)
		} else {
			set(this, 'showErrors', true);
		}
	}).drop(),

	actions: {

		addFieldToList() {
			get(this,'model.fields').addObject(this.currentFragment);
			set(this, 'toggleCreateModal', false);
		},

		setDropdownFields() {
			this.fetchDropdownFields.perform();
		},

		showModal(isEdit, field){
			let fragment = isEdit ? field : this.store.createFragment('fragments/business-object/field');
			setProperties(this, {
				'currentFragment': fragment,
				'toggleCreateModal': true,
				'isEdit': isEdit,
				'disableField': this.currentAccount.hasTempFeature('ticket_custom_lookup') &&
														field?.name && 
														this.model.formOptions.fs_identity_fields === field.name
			});
		},

		openEditModal() {
			set(this, 'currentModel', this.store.createRecord('business-object', {
				title: this.model.title,
				description: this.model.description
			}));
			set(this, 'editBOToggle', true)
		},

		saveBusinessObject: function() {
			this.saveBusinessEntity.perform();
		},

		// Delete a business object entity
		deleteBusinessObject: function(toggleParam) {
			this.model.destroyRecord().then(() => {
				get(this, 'flashMessages').success(get(this, 'intl').t('fs.business_objects.delete_success'));
				get(this, 'router').transitionTo('admin.business_objects.index');

			}).catch(() => {
				get(this, 'flashMessages').danger(get(this, 'intl').t('fs.errors.something_went_wrong'));
				set(this, toggleParam, false);
				// changing from uncommitted state to initial state to allow further operations on the model
				this.model.transitionTo('loaded.saved');
			});
		},
		closeDeleteModal() {
			this.flashMessages.success(this.intl.t('fs.business_objects.delete_success'));
			setProperties(this, {
				'showDeleteModal': false
			});
			this.router.transitionTo('admin.business_objects.index');
		}
	}
});
