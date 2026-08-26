/* eslint-disable ember/avoid-leaking-state-in-ember-objects */
import Component from '@ember/component';
import {
	computed,
	get,
	set,
	setProperties
} from '@ember/object';
import { notEmpty } from '@ember/object/computed';
import { task } from 'ember-concurrency';
import {inject as service} from '@ember/service';
import Table from 'ember-light-table';
import { LOCATION, FIELD_ID_MAPPING, LOOKUP_ID, LOOKUP_FIELD_TYPE, RECORDS_PER_PAGE, DEPENDENT_LABEL, RECORD_DISPLAY_ID, GET_ISO_FORMAT_FOR_BO, MAP_FIELD_OPTIONS, UPLOAD_FILE_STEP_OPTIONS } from 'freshservice/constants/business-object-constants';
import { getSafeFieldName, applyShadowFieldAliases } from 'freshservice/utils/business-object';
import { A } from '@ember/array';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';

export default Component.extend({
	fetch: service(),
	intl: service(),
	moment: service(),
	currentAccount: service(),

	meta: 0,
	toggleRecordModal: false,
	toggleExportModal: false,
	lookUpFieldsChecked: false,
	currentRecord: null,
	isRecordUpdate: false,
	isNewRecord: false,
	// Pagination data
	currentPage: 0,
	pageHistory: A([]),
	perPage: RECORDS_PER_PAGE,
	nextPageDisabled: false,
	totalRecordsCount: 0,
	showImportModal: false,
	importParams: {},
	emailLookups: ["agent", "requester"],
	lookup: ["lookup"],

	dateFieldsMap: {},
	wsUrlPrefix: workspaceUrlPrefix(),
	showDeleteModal: false,
	mapFieldOptions: MAP_FIELD_OPTIONS,
	uploadFileStepOptions: UPLOAD_FILE_STEP_OPTIONS,

	init() {
		this._super(...arguments);

		// have date field map
		this.model.fields.forEach(field => {
			if(field.type === 'DATE' || field.type === 'DATE_TIME' && field.visible) {
				this.dateFieldsMap[field.name] = field.type;
			}
		});

		this.fetchRecordsAPI.perform();
	},

	hasSelection: notEmpty('table.selectedRows'),

	didRender() {
		this._super(...arguments);
		// Here we check if the model is refreshed, if true we newly make a records API call
		//  to fetch the records separately, since on the page load we won't receive records in API
		// We need to fetch records only when the user switches to records tab
		if (this.refreshObjectRecords) {
			this.fetchRecordsAPI.perform('', false, false);
			set(this, 'refreshObjectRecords', false)
		}
		if (this.deleteObjectRecords) {
			this.deleteAllRecords.perform();
			set(this, 'deleteObjectRecords', false);
		}
	},

	isSelectAllEnabled: computed('table', function () {
		return true;
	}),

	columns: computed('model.fields.@each', function () {
		let cols = [];

		// First Column - to render the checkbox
		cols.push({
			valuePath: 'isSelected',
			label: ' ',
			width: '5px',
			sortable: false,
			cellClassNames: 'check-box-cell',
			classNames: 'check-box-header',
			cellComponent: 'module-sam/light-table-components/checkbox-cell'
		});

		// Dynamic columns based on the fields created under a business object entity
		this.model.fields.forEach(field => {
			// If field is location, we alter the choices to a compatible form - {id, value, level}
			if (field.fieldOptions.fieldType == LOOKUP_ID && field.fieldOptions.sourceId == LOCATION) {
				let list = [];
				this.constructLocGroups(field.choices, list);
				// eslint-disable-next-line ember/no-side-effects
				set(field, 'choices', list);
			}

			//translation for Record ID
			if (field.name == 'bo_display_id') {
				field.label = get(this, 'intl').t('fs.business_objects.bo_display_id');
			}

			// Only visible fields are rendered as columns in a table
			if ((field.visible || field.name === RECORD_DISPLAY_ID)) {
				cols.push({
					width: '150px',
					sortable: false,
					label: field.label,
					field_type: field.type,
					valuePath: getSafeFieldName(field.name),
					fields: field.fields,
					fieldChoices: field.choices,
					cellComponent: 'module-business-objects/records-list/table/inline-editor'
				})
			}
		});
		return cols;
	}),

	table: computed('model.{fields.@each,records.@each}','isRecordUpdate', function() {
		let table = Table.create({columns : get(this, 'columns'), rows: this.model.records});
		let sortColumn = get(table, 'allColumns').findBy('valuePath', get(this, 'sortBy'));
		if (sortColumn) {
			// eslint-disable-next-line ember/no-side-effects
			setProperties(sortColumn, {
				'sorted': true,
				'ascending': (this.dir === 'asc' ? true : false)
			})
		}
		// eslint-disable-next-line ember/no-side-effects
		set(this, 'isNewRecord', false);

		return table;
	}),

	importParamsObj: computed('importParams', 'model.id', function() {
		return {
			IMPORT_STATUS_URL : `${this.wsUrlPrefix}custom_objects/${this.model.id}/show_import`,
			FIELD_MAPPING_URL : `${this.wsUrlPrefix}custom_objects/${this.model.id}/map_fields`,
			IMPORT_URL : `${this.wsUrlPrefix}custom_objects/${this.model.id}/import_data`,
			SAMPLE_CSV_URL: `/api/_/${this.wsUrlPrefix}custom_objects/${this.model.id}/sample_csv`
		}
	}),

	// This function spreads the nested objects into array of objects
	// Eg: {value: 'Asia', children: [{value: 'India'},{value: 'China'}]} ===> [{value: 'Asia'},{value: 'India'},{value: 'China'}]
	constructLocGroups: function(choices, list) {

		choices.forEach(choice => {
			let ch = {};
			if(choice['metadata']){
				ch['id'] = choice['metadata']['id'];
				ch['value'] = choice['metadata']['name'];
				ch['level'] = `level-${choice['metadata']['level']}`;
			}
			else{
				ch = choice;
			}
			list.push(ch);
			if(choice.children && choice.children.length) {
				// Recursively calling the same methid on children
				this.constructLocGroups(choice.children, list, true);
			}
		})
	},

	// This function creates a custom field which holds the field type
	// Supported field types: Dependent, Location, Lookup, Dropdown
	getFieldType(field) {
		// Location fields have sourceId 6 and fieldType 1, must return 'location' not 'lookup'
		// All other fields (including shared fields with sourceId 7): use fieldType
		return (field.sourceId == LOCATION && field.fieldType == LOOKUP_FIELD_TYPE) ?
					FIELD_ID_MAPPING[field.sourceId]
					: FIELD_ID_MAPPING[field.fieldType];
	},

	renderRow() {
		let obj = {};
		this.model.fields.forEach(field => {
			if((field.visible || field.name === RECORD_DISPLAY_ID)) {
				obj[field.name] = {
					'value': null,
					'errors': '',
					'type': field.type,
					'required': field.required,
					'label': field.label,
					'choices': field.choices,
					'sourceName': field.fieldOptions && field.fieldOptions.sourceName,
					'selectedChoice': null,
					'sourceID': field.fieldOptions && field.fieldOptions.sourceId,
					'fields': field.fields,
					'isUneditable': field.name === RECORD_DISPLAY_ID,
				};
				obj[field.name]['type'] = field.fieldOptions.fieldType ? this.getFieldType(field.fieldOptions) : field.type;

				if(field.fieldOptions.sourceName === 'custom_object'){
					obj[field.name]['custom_object_id'] = field.fieldOptions.lookupCOId;
				}
			}
		})
		return obj;
	},

	changeRecordStructure: function(records) {
		let recList = A([]);
		records.forEach(record => {
			if(record.data) {
				let key;
				for(key in this.dateFieldsMap) {
					if(key in record.data) {
						if(this.dateFieldsMap[key] === 'DATE') {
							record.data[key] = GET_ISO_FORMAT_FOR_BO(record.data[key], get(this, 'moment'), true);
						} else if(this.dateFieldsMap[key] === 'DATE_TIME') {
							record.data[key] = GET_ISO_FORMAT_FOR_BO(record.data[key], get(this, 'moment'), false);
						}
					}
				}
				const structuredRecord = { ...record.data, id: record.id };
				applyShadowFieldAliases(structuredRecord, record.data);
				recList.pushObject(structuredRecord);
			}
		})
		return recList;
	},

	fetchRecordsAPI: task(function* (params = '', isPrevious = false, changePgNo = true) {
		let res = yield get(this, 'fetch').request(`${this.wsUrlPrefix}custom_objects/${this.model.id}/show_records${params}`)

		if(res) {
			let records = A([]);
			if(res.records.length) {
				records = this.changeRecordStructure(res.records, records);
			}
			setProperties(this, {
				'model.records': records,
				'currentPage': changePgNo ? (isPrevious ? this.currentPage - 1 : this.currentPage + 1) : this.currentPage,
				'totalRecordsCount': res.total_records,
				'nextPageDisabled': !res.next_page_link
			});

			if(!isPrevious) {
				let current = this.pageHistory.find(page => page.currentPage == this.currentPage - 2),
				pageObject = {
					'prev': current && current['next'] || '',
					'next': res.next_page_link,
					'currentPage': this.currentPage
				},
				page = this.pageHistory.find(page => page.currentPage == this.currentPage);

				if(!page) {
					this.pageHistory.pushObject(pageObject);
				} else {
					page.next = pageObject.next;
				}
			}
		}
	}).drop(),

	deleteAllRecords: task(function* (){
		const url = `${this.wsUrlPrefix}custom_objects/${this.model.id}`;
		let res = yield this.fetch.request(`${url}/show_records`);
		if(res && res.records.length) {
			yield this.fetch.request(`${url}/delete_records`, {
				method: 'PUT',
				body: {
					record_ids: res.records.map(record => record.id)
				}
			}).then(() => {
				this.flashMessages.success(this.intl.t('fs.business_objects.delete_record_message'));
			});
		}
	}).drop(),

	deleteRecords: task(function* () {
		let selectedRows = this.get('table.selectedRows');
		let record_ids = selectedRows.map((value) => value.get('id'));

		let body = {
			record_ids
		}
		yield get(this, 'fetch').request(`${this.wsUrlPrefix}custom_objects/${this.model.id}/delete_records`, {
			method: 'PUT',
			body
		})
		.then(() => {
			this.get('table.selectedRows').setEach('selected', false);
			setProperties(this, {
				'recordDeleteToggle': false
			});
			this.fetchRecordsAPI.perform('', false, false);

			get(this, 'flashMessages').success(get(this, 'intl').t('fs.business_objects.delete_record_message'));
		})
		.catch(() => {
			set(this, 'recordDeleteToggle', false);
			get(this, 'flashMessages').danger(get(this, 'intl').t('fs.errors.something_went_wrong'));
		})
		.finally(() => {
			if (this.showDeleteModal) {
				set(this, 'showDeleteModal', false);
			}
		});
	}).drop(),

	startExport: task(function* () {
		yield get(this, 'fetch').request(`${this.wsUrlPrefix}custom_objects/${this.model.id}/export_object_records`, {
			method: 'POST',
			body: { look_up_fields: get(this, 'lookUpFieldsChecked') }
		})
		.then(() => {
			set(this, 'toggleExportModal', false);
			set(this, 'lookUpFieldsChecked', false);
			get(this, 'flashMessages').success(get(this, 'intl').t('fs.business_objects.export_success'));
		})
		.catch(() => {
			set(this, 'toggleExportModal', false);
			set(this, 'lookUpFieldsChecked', false);
			get(this, 'flashMessages').danger(get(this, 'intl').t('fs.errors.something_went_wrong'));
		})
	}).drop(),

	actions: {
		// Pagination Controls
		nextPageClick() {
			let current = this.pageHistory.find(page => page.currentPage == this.currentPage);
			this.fetchRecordsAPI.perform(`?next_page_link=${encodeURIComponent(current.next)}`);
		},

		prevPageClick() {
			let current = this.pageHistory.find(page => page.currentPage == this.currentPage);
			this.fetchRecordsAPI.perform((current.prev === '' ?  '' :  `?next_page_link=${encodeURIComponent(current.prev)}`), true);
		},

		// Table actions
		deleteRow() {
			this.deleteRecords.perform();
		},

		addRecord() {
			setProperties(this, {
				'currentRecord': this.renderRow(),
				'toggleRecordModal': true,
				'isNewRecord': true
			})
		},

		toggleIncludeLFFields(){
			set(this,'lookUpFieldsChecked',!this.lookUpFieldsChecked)
		},

		cellClick(column, row) {
			setProperties(this, {
				'currentRecord': this.renderRow(),
				'isRecordUpdate': false,
				'isNewRecord': false
			})
			Object.keys(this.currentRecord).forEach(key => {
				set(this, `currentRecord.${key}.value`, row.content[key])

				if(this.currentRecord[key]["choices"].length && typeof row.content[key] !== 'object') {
					set(this, `currentRecord.${key}.selectedChoice`, this.currentRecord[key]["choices"].find(choice => choice.id == row.content[key]))
				}

				if(this.lookup.includes(this.currentRecord[key]["type"])) {
					let selected = this.currentRecord[key]["value"];
					if(this.emailLookups.includes(this.currentRecord[key]["sourceName"])) {
						if(selected) {
							let details = selected.value && `${selected.value} <${selected.email}>` || '';
							set(this, `currentRecord.${key}.value`, {...selected, details})
						}
					}
					set(this, `currentRecord.${key}.selectedChoice`, row.content[key])
				}
				if(this.currentRecord[key]['type'] === DEPENDENT_LABEL) {
					this.currentRecord[key].fields.forEach(field => {
						this.currentRecord[key][field['name']] = row.content[field['name']];
					});
				}
			})
			setProperties(this, {
				'currentRecord.id': row.content.id,
				'toggleRecordModal': true
			})
		},

		toggleImportModal() {
			set(this, 'showImportModal', !this.showImportModal);
		}
	}
});
