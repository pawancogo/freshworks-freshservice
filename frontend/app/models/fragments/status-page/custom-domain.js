import { attr } from '@ember-data/model';
import Fragment from 'ember-data-model-fragments/fragment';
/**
 * StatusPage - status-page model -> settings fragment -> custom-domain 
 */
export default class StatusPageCustomDomainFragment extends Fragment {
	@attr('string') cname_key;
	@attr('string') cname_value;
	@attr('string') ssl_state;
}
