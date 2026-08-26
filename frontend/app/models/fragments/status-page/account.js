import { attr } from '@ember-data/model';
import Fragment from 'ember-data-model-fragments/fragment';

export default class StatusPageAccountFragment extends Fragment {

	@attr('number', { readOnly: true }) productAccountId;
	@attr('string') productSubdomain;
	// 0 - Inactive, 1 - Active, 2 - Trial
	@attr('number', { readOnly: true }) state;

}
