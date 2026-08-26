import { attr } from '@ember-data/model';
import Fragment from 'ember-data-model-fragments/fragment';

export default class StatusPageReplyEmailFragment extends Fragment {
	@attr('string') verified_email;
	@attr('string') verified_type;
	@attr('string') draft_email;
}
