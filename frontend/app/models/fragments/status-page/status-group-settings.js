import { attr } from '@ember-data/model';
import Fragment from 'ember-data-model-fragments/fragment';
/**
 * StatusPage Service's groups and sub-groups settings
 */
export default class StatusPageServiceGroupSettingsFragment extends Fragment {

	@attr('boolean', {
		defaultValue() {
			return true;
		}
	}) uptime_history;
	@attr('boolean') expand_on_load;

}
