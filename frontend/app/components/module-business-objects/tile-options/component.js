import Component from '@ember/component';
import { get, set, computed } from '@ember/object';
import {inject as service} from '@ember/service';
import { task } from 'ember-concurrency';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';
import { REQUESTER_DETAILS } from 'freshservice/constants/business-object-constants';
import { fieldLabelsForAccount } from 'freshservice/utils/business-object';

export default Component.extend({
	fetch: service(),
	currentAccount: service(),
	
	itemFields: null,
	requesterDetails: REQUESTER_DETAILS,
	markAsIdentity: false,

	init() {
		this._super(...arguments);

		set(this, 'fieldLabels', fieldLabelsForAccount(this.currentAccount.hasFeature('msp_plugin')));

		// If the user selects a particular service item, we fetch fields respective to that item.
		if(this.selectedCatField) {
			this.fetchCatItemfields.perform(this.selectedCatField);
		}
	},

	fetchCatItemfields: task(function* (selected) {
		let response = yield get(this, 'fetch').request(`${workspaceUrlPrefix()}custom_objects/service_catalog_fields?item_id=${selected.id}`, {
			method: 'GET'
		});
		set(this, 'itemFields', response.fields);
		if(this.field.fieldId) {
			let selectedSubField = response.fields.find(field => field.id == this.field.fieldId)
			set(this, 'selectedSubField', selectedSubField)
		}
	}).drop(),

	ticketCustomLookupEnabled: computed(function() {
		return this.currentAccount.hasTempFeature('ticket_custom_lookup');
	}),

	actions: {
		changeField: function(selected) {
			get(this, 'changeField')(selected)
		},
		changeSubField: function(selected) {
			get(this, 'changeSubField')(selected)
		},
		changeCatField: function(selected) {
			get(this, 'changeCatalogItemField')(selected)
			this.fetchCatItemfields.perform(selected);
		},
		toggleIdentity(targetElm) {
	        set(this, 'markAsIdentity', targetElm.target.checked);
			if(this.ticketCustomLookupEnabled) {
				set(this, 'model.required', this.markAsIdentity);
				this.disableRequiredField(this.markAsIdentity);
			}
	    }
	}
});
