import  { attr } from '@ember-data/model';
import Fragment from 'ember-data-model-fragments/fragment';

export default class StatusPageBadgeSettingsFragment extends Fragment {

	@attr('string') status_label;

	@attr('string') text;

	@attr('string') text_color;

	@attr('string') text_bg_color;

	@attr('string') timestamp_color;

	@attr('boolean') rounded;

	@attr('boolean') display_timestamp;

	@attr('number') tile_format;

}
