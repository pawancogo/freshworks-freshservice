import { attr } from '@ember-data/model';

import Fragment from 'ember-data-model-fragments/fragment';

export default class TableHeader extends Fragment {
	@attr('string') key;
	@attr('string') name;
	@attr('string') label;

	@attr('number') position;

	@attr('boolean') fixed;
	@attr('boolean') frozen;
	@attr('boolean') default;
	@attr('boolean') selected;
	@attr('boolean') isSortable;
	@attr('boolean') disableReorder;

	@attr() nested;
	@attr() include;
	@attr() date_only;
	@attr() field_type;
}
