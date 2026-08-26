import { attr } from '@ember-data/model';
import Fragment from 'ember-data-model-fragments/fragment';
import { fragmentArray, fragment } from 'ember-data-model-fragments/attributes';
/**
 * StatusPage - status-page model -> settings Fragment -> basic-settings
 */
export default class StatusPageBasicSettingsFragment extends Fragment {

	@attr('string') logo_link;
	@attr('string') favicon_link;
	@attr('string') top_band_text
	@attr('string') search_engine_visibility;
	@attr('string') website_link;
	@attr('string') support_url;
	@attr('string') report_problem_url;
	@attr('string') phone_number;
	@attr('string') copyright;
	@attr('string') google_analytics_tracking_id;

	@fragmentArray('fragments/status-page/footer-link') footer_links;

	@fragment('fragments/status-page/seo-meta') seo_meta;

}
