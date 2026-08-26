import Component from '@glimmer/component';

import { action } from '@ember/object';

import {
	SET_DATE_FIELDS,
	MULTIPLE_DD_OPERATORS
} from 'freshservice/constants/advanced-view-query-form';

import { 
	modifiedSearchQuery, searchQueryPath
} from 'freshservice/utils/autocomplete-field';

export default class UiComponentsCommonModuleAdvancedViewQueryFormEntityFieldsFilterSectionValueInputField extends Component {
	dateFields = SET_DATE_FIELDS;

	@action
	enableMultipleChoice(operator) {
		return MULTIPLE_DD_OPERATORS.includes(operator);
	}

	get searchQueryPath(){
		return searchQueryPath(this.args.fieldName);
	}

	modifySearchQuery = (model, url, term) => {
		return modifiedSearchQuery(model, url, term, this.args.fieldName);
	}
}
