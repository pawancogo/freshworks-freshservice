import Component from '@ember/component';

import { get, set } from '@ember/object';
import { task } from 'ember-concurrency';
import {inject as service} from '@ember/service';
import TimeUtil from 'freshservice/utils/time-util';
import { DEPENDENT_LABEL, GET_ISO_FORMAT_FOR_BO, NUMBER_TYPE, NATIVE_OBJECT_IDS } from 'freshservice/constants/business-object-constants';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';

export default Component.extend({
	fetch: service(),
	intl:service(),
	moment: service(),
	currentAccount: service(),

	wsUrlPrefix: workspaceUrlPrefix(),

	isFormValid: function() {
		let isValid = true;
		Object.keys(this.currentRecord).forEach(key => {
			if(!this.currentRecord[key]["isUneditable"] && 
				((this.currentRecord[key]["required"] && 
				!this.isRecordHasValue(this.currentRecord[key])) || 
				this.currentRecord[key]["errors"]))  {
				isValid = false;
			}
		})
		return isValid;
	},

	isRecordHasValue: function(record) {
		return record.type === NUMBER_TYPE ? typeof record.value === 'number' : record.value;
	},

	processRecord: function() {
		let obj = {};
		Object.keys(this.currentRecord).forEach(key => {
			if(this.currentRecord[key]['type'] === DEPENDENT_LABEL) {
				let selected = this.currentRecord[key];
				for(let i = 0; i < selected.fields.length; i++) {
					let index = i === 0 ? 'value' : selected.fields[i].name;
					obj[selected.fields[i].name] = selected[index] && selected[index]['id']
				}
			} else if(this.currentRecord[key]['selectedChoice'] && Object.keys(this.currentRecord[key]['selectedChoice']).length) {
				let selected = this.currentRecord[key]['selectedChoice']['id'];
				obj[key] = selected ? (this.currentAccount.hasTempFeature('co_lookup_field_type') && ['lookup', 'location'].includes(this.currentRecord[key]['type']) && NATIVE_OBJECT_IDS.includes(parseInt(this.currentRecord[key]['sourceID'])) ? selected : `${selected}`) : null;
			} else if(this.currentRecord[key].type === "DATE") {
				if (this.currentRecord[key].value) {
					// UTC to Lego Format
					obj[key] = TimeUtil.getDateOnly(this.currentRecord[key].value, get(this, 'moment'));
				} else {
					obj[key] = null;
				}
			} else if(this.currentRecord[key].type === "DATE_TIME") {
				if (this.currentRecord[key].value) {
					// UTC to Lego Format
					obj[key] = get(this, 'moment').moment(this.currentRecord[key].value).locale('en').format('YYYY-MM-DDTHH:mm:ss');
				} else {
					obj[key] = null;
				}
			}
			else {
				obj[key] = this.currentRecord[key]["value"]
			}
		})
		return obj;
	},

	saveRecordToModel: function(rec) {
		rec =  { ...rec.data, id: rec.id };
		this.setLookupValues(rec);
		this.model.records.forEach((record, i, arr) => {
			if(record.id == rec["id"]) {
				arr[i] = rec
				set(this, 'isRecordUpdate', true);
			}
		})
		if(!this.isRecordUpdate) {
			this.fetchRecordsAPI('', false, false);
		}
	},

	setLookupValues: function(item) {
		Object.keys(item).forEach(key => {
			if(this.currentRecord[key]) {
				let type = this.currentRecord[key]['type'];

				if(type === 'lookup') {
					item[key] = this.currentRecord[key]["selectedChoice"];
				} else if(type === 'DATE') {
					item[key] = GET_ISO_FORMAT_FOR_BO(item[key], get(this, 'moment'), true);
				} else if(type === 'DATE_TIME') {
					item[key] = GET_ISO_FORMAT_FOR_BO(item[key], get(this, 'moment'), false);
				}
			}
		})
		return item;
	},

	updateRecord: task(function* () {
		let endpoint = '';
		let body = {
			data: this.processRecord()
		}
		if(this.currentRecord.id) {
			body["id"] = this.currentRecord.id;
			endpoint = 'update_record';
		} else {
			endpoint = 'add_record';
		}
		if(this.isFormValid()) {
			yield get(this, 'fetch').request(`${this.wsUrlPrefix}custom_objects/${this.model.id}/${endpoint}`, {
				method: 'POST',
				body
			})
			.then((res) => {
				if(res.business_object) {
					this.saveRecordToModel(res.business_object);
					set(this, 'toggleRecordModal', false)
				} else {
					get(this, 'flashMessages').danger(get(this, 'intl').t('fs.errors.something_went_wrong'));
				}
			})
			.catch(() => {
				get(this, 'flashMessages').danger(get(this, 'intl').t('fs.errors.something_went_wrong'));
			})
		} else {
			Object.keys(this.currentRecord).forEach(key => {
				if(this.currentRecord[key]["required"] && !this.currentRecord[key]["value"]) {
					set(this, `currentRecord.${key}.errors`, get(this, 'intl').t('fs.blank'))
				}
			})
		}

	}).drop(),

	actions: {
		submitRecord: function(event) {
			event?.preventDefault();
			this.updateRecord.perform();
		}
	}
});
