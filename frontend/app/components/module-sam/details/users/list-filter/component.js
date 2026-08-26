import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { jsonStringify, deepCloneNestedObject } from 'freshservice/utils/common';
import { isEmpty } from '@ember/utils';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { USERS_FILTER_FIELDS, SEARCHABLE_FIELDS, DATA_TYPE_FIELD_MAPPING } from 'freshservice/constants/sam/sam-constants';



export default class ListFilterComponent extends Component {
	@service store;
	@service fetch;
	@service currentAccount;

	@tracked filterFields;
	searchableFields = SEARCHABLE_FIELDS;

	constructor() {
		super(...arguments);
		this.initFilterOptions();
	}

	get filterParam() {
		if ( this.args.filter instanceof Array ) {
			return this.args.filter;
		}
		return this.args.filter === 'all' || isEmpty(this.args.filter) ? [] : JSON.parse(this.args.filter);
	}

	initFilterOptions() {
		let filterFields =  deepCloneNestedObject(USERS_FILTER_FIELDS);
		let sourceList = [];
		let sources = this.args.meta.sources || {};
		let states = this.args.meta.states || [];
		let isApplicationSaasType = this.args.meta.isApplicationSaasType;

		/* Adding Additional Columns for SaaS Apps */
		let usageColumns = this.args.meta.usageColumns || {};
		filterFields.push(...this.getAdditionalColumnFilters(usageColumns));
		for (let key in sources) {
			sourceList.push({
				name: key,
				value: sources[key]
			});
		}
			if (!isApplicationSaasType) {
					// Remove the state field if the application is not of type SaaS
					filterFields = filterFields.filter(field => field.name !== 'state');
			}

		for(let i = 0; i < filterFields.length; i++){
			if(filterFields[i].name === 'source'){
				filterFields[i].choices = sourceList;
			}
			else if(filterFields[i].name === 'state'){
					filterFields[i].choices = states.map((state,index) => ({ name: index.toString(), value: state }));
			}
		}

		this.filterFields = filterFields;
	}

	getAdditionalColumnFilters(usageColumns){
			return Object.entries(usageColumns).map(([filter, filterObject]) => {
					this.searchableFields.push(filter);
					let choices = filterObject['choices'] || []
					choices = choices.map((choice, index) => ({ name: index, value: choice }));
					const fieldTypeData = this.getDataTypeFieldMapping(filterObject.data_type);
					return {
							name: filter,
							label: filter,
							remote: false,
							default: true,
							translationKey: `fs.applications.detail.user.additional_columns.${filter}`,
							optionName: 'name',
							dataSelectorKey: 'name',
							choices,
							...fieldTypeData
					};
			});
	}

	getDataTypeFieldMapping(dataType){
		//Extract df_string_xx -> df_string, df_string_array_xx -> df_string_array, df_number_xx -> df_number,
		return DATA_TYPE_FIELD_MAPPING[dataType.slice(0, -3)];
	}

	@action
	resetFilter() {
		this.args.refreshFilter('all', true);
	}

	@action
	applyFilter(filters) {
		filters = !isEmpty(filters) ? jsonStringify(filters) : 'all';
		this.args.refreshFilter(filters);
	}
}
