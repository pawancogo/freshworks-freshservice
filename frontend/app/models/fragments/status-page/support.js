import { attr } from '@ember-data/model';
import Fragment from 'ember-data-model-fragments/fragment';
/**
 * StatusPage - status-page model -> settings Fragment -> support
 */

export default class StatusPageSupportFragment extends Fragment {
	@attr('string') portal_url;
	@attr('string') phone_number;
	@attr('string') report_problem_url;
}
