import Component from '@ember/component';
import { FIELD_TYPES, FIELD_HEADERS, REQUESTER_DETAILS } from 'freshservice/constants/business-object-constants';
import { fieldLabelsForAccount } from 'freshservice/utils/business-object';
import { get, setProperties, computed, set } from '@ember/object';
import {inject as service} from '@ember/service';
import { task } from 'ember-concurrency';

export default Component.extend({
	fetch: service(),
	router: service(),
	store: service(),
	intl:service(),
	currentAccount: service(),

	defaultHeaders: FIELD_HEADERS,
	fieldTypes: FIELD_TYPES,
	requesterDetails: REQUESTER_DETAILS,
	fieldDeleteToggle: false,
	selectedField: null,
	deleteText: '',
	isLastField: false,
	showDeleteModal: false,

	init() {
		this._super(...arguments);

		set(this, 'fieldLabels', fieldLabelsForAccount(this.currentAccount.hasFeature('msp_plugin')));

		this.getLookupCOLabel();
	},

	// Computed property to display only the visible fields
	hasVisibleFields: computed('model.fields.@each', function() {
		return this.visibleFields() > 0;
	}),

	visibleFields: function() {
		let visibleFields = this.model.fields.filter(field => (field.visible && field._id))
		return visibleFields.length;
	},

	deleteField: task(function* (field) {
		this.model.rollbackAttributes();
		set(this, 'deleteToggle', false)
		this.model.fields.removeObject(field);
		if(field.name === get(this,'model.formOptions.fs_identity_fields')){
				delete this.model.formOptions.fs_identity_fields;
		}
		yield this.model.save()
			.then(() => {
				const visibleFieldsLength = this.visibleFields();
				if (!visibleFieldsLength) {
					// deleted field is the last field: so delete all records
					set(this, 'deleteObjectRecords', true);
				}
			})
			.catch(() => {
				get(this, 'flashMessages').danger(get(this, 'intl').t('fs.errors.something_went_wrong'))
			})
			.finally(() => {
				if (this.showDeleteModal) {
					set(this, 'showDeleteModal', false);
				}
			});
	}).drop(),

	getLookupCOLabel: function() {
		this.coLabels = {};
		this.dropdownFields.lookup[1].options.forEach((obj) => {
			this.coLabels[obj.id] = obj.label;
		});
	},

	actions: {
		showModal(isEdit, field) {
			get(this, 'showModal')(isEdit, field);
		},

		deleteField() {
			if(this.isLastField) {
				set(this, 'isLastField', false);
				get(this, 'deleteBusinessObject')('deleteToggle');
			} else {
				this.deleteField.perform(this.selectedField)
			}
		},

		// Three cases to handle the field deletion
		removeField(field) {
			if(this.visibleFields() > 1) {
				if(this.model.recordsCount > 0) {			// Case 1 - Field associated with records is deleted
					setProperties(this, {
						'selectedField': field,
						'deleteText': get(this, 'intl').t('fs.business_objects.delete_field_message'),
						'deleteToggle': true
					})
				} else {
					this.deleteField.perform(field)			// Case 2 - Field with no records associated is deleted
				}
			} else {
				// Case 3 - Last field in the Business object is deleted
				setProperties(this, {
					'deleteText': get(this, 'intl').t('fs.business_objects.last_field_delete_msg'),
					'isLastField': true,
					'deleteToggle': true
				})
			}
		},
		openDeleteFieldModal(field) {
			setProperties(this, {
				'selectedField': field,
				'showDeleteModal': true
			})
		},
		removeCOField() {
			this.deleteField.perform(this.selectedField);
		}
	}
});
