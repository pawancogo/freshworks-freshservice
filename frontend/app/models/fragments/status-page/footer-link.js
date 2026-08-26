import { attr } from '@ember-data/model';
import Fragment from 'ember-data-model-fragments/fragment';
/**
 * StatusPage - status-page model -> settings Fragment -> basic-settings -> footer-link
 */
export default class StatusPageFooterLinkFragment extends Fragment {

	@attr('string') link;
	@attr('string') name;

}
