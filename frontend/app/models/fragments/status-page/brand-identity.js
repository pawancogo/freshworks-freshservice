import { attr } from '@ember-data/model';
import Fragment from 'ember-data-model-fragments/fragment';
/**
 * StatusPage - status-page model -> settings fragment -> brand-identity 
 */
export default class StatusPageBrandIdentityFragment extends Fragment {

	@attr('string') tab_active_bg_color;
	@attr('string') tab_active_color;
	@attr('string') tab_inactive_bg_color;
	@attr('string') tab_inactive_color;
	@attr('string') base_color;
	@attr('string') base_font;
	@attr('string') secondary_color;
	@attr('string') secondary_font;
	@attr('string') body_bg_color;
	@attr('string') footer_bg_color;
	@attr('string') divider_color;
	@attr('string') header_bg_color;
	@attr('string') heading_color;
	@attr('string') heading_font;
	@attr('string') link_color;
	@attr('string') link_hover_color;
	@attr('string') button_bg_color;

}
