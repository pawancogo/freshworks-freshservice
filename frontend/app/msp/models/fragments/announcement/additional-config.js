import Fragment from 'ember-data-model-fragments/fragment';
import { attr } from '@ember-data/model';

export default class AdditionalConfig extends Fragment {
	@attr('boolean', { defaultValue: true }) email_all_audience;
}
