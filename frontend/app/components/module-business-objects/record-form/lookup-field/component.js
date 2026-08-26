import Component from '@ember/component';
import {
	computed,
	get,
	set,
	setProperties
} from '@ember/object';
import {inject as service} from '@ember/service';
import { URLS, USER_LOOKUPS, WS_SPECIFIC_AUTOCOMPLETE_FIELDS } from 'freshservice/constants/business-object-constants';

export default Component.extend({
	fetch: service(),
	intl:service(),
	currentAccount:service(),
	
	urls: URLS,
	fieldOptions: null,

	init() {
		this._super(...arguments);
		
		if(this.field.custom_object_id){
			this.fieldOptions = { 'hasDefaultChoices': true };
		}
	},

	getLabel: computed(function() {
		return USER_LOOKUPS[this.field.sourceName] || 'value';
	}),

	getLookupURL: computed(function(){
		let field_url = this.hosturl + this.urls[this.field.sourceID];
		
		if(this.field.custom_object_id) {
			field_url = `${field_url}${this.field.custom_object_id}`;
		}

		// add workspace id query param
		if (WS_SPECIFIC_AUTOCOMPLETE_FIELDS.includes(this.field.sourceName) && this.currentAccount.currentWorkspaceId) {
			const delimeter = field_url.includes('?') ? '&' : '?';
			field_url = `${field_url}${delimeter}workspace_id=${this.currentAccount.currentWorkspaceId}`;
		}

		return field_url;
	}),

	hosturl: computed(function() {
		return get(this, 'fetch').host;
	}),
	
	actions: {
		updateLookup: function(field, attr, obj, selected) {
			if (this.currentAccount.hasTempFeature('co_lookup_field_type') && obj && obj.record_id) { // only for custom object lookup need to save record_id instead of id only during save
				obj.id = obj.record_id;
			}
			setProperties(field, {
				[attr]: obj,
				'selectedChoice': obj,
				'errors': ''
			})
			set(selected, 'selectedValue', obj)
			set(this, 'saveDisabled', false);
			return obj;
		}
	}
});
