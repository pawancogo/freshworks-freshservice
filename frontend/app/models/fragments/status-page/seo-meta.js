import { attr } from '@ember-data/model';
import Fragment from 'ember-data-model-fragments/fragment';
/**
 * StatusPage - status-page model -> settings Fragment -> basic-settings -> seo-meta
 */
export default class StatusPageSeoMetaFragment extends Fragment {

	@attr('string') title;
	@attr('string') keywords;
	@attr('string') description;

}
