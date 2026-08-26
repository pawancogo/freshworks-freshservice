import { attr } from '@ember-data/model';
import Fragment from 'ember-data-model-fragments/fragment';

export default class Preferences extends Fragment {
	@attr('number') logo_id;
	@attr('string') logo_icon;
	@attr('string') business_function;
	@attr('boolean') personalized_email_replies;
	@attr('boolean') remove_quoted_text;
}
