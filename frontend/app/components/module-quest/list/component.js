
import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';

//constants
 import { QUEST_BADGES_PATHS, FILTER_QUERY_PARAMS} from 'freshservice/constants/quest/quest-constants';
 
export default class Details extends Component {
	@tracked model = null;
	@service currentUser;
	@service intl;
	
	quest_badges_path=QUEST_BADGES_PATHS;
	filter_query_params=FILTER_QUERY_PARAMS;

	filterOptions = [
		{ displayLabel: this.intl.t('fs.quest.all_achievement'), value: FILTER_QUERY_PARAMS.ALL },
		{ displayLabel: this.intl.t('fs.quest.un-achieved'), value: FILTER_QUERY_PARAMS.UNACHIEVED }
	];
	
	get selectedFilter() {
		return this.filterOptions.find(option => option.value === this.args.filter) || this.filterOptions[0];
	}
 	
	get userName() {
		return this.currentUser.get('userName');
	}

	get isFiltered() {
		return this.selectedFilter.value !== FILTER_QUERY_PARAMS.ALL;
	}
	
	@action
	didInsert(element) {
		element.focus();
	}

	@action
	setQueryParam(key, value, dropdown) {
		this.args.setQueryParam(key, value);
		dropdown.actions.close();
	}
}