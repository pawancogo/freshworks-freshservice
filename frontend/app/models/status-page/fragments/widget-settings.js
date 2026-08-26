import  { attr } from '@ember-data/model';
import Fragment from 'ember-data-model-fragments/fragment';

export default class StatusPageWidgetSettingsFragment extends Fragment {

	@attr('string') incident_text_color;

	@attr('string') maintenance_text_color;

	@attr('string') incident_bg_color;

	@attr('string') maintenance_bg_color;

	@attr('number') position;

}
