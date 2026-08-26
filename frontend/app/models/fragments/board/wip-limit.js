import Fragment from 'ember-data-model-fragments/fragment';

import { attr } from '@ember-data/model';

export default class WipLimit extends Fragment{
	@attr('number') column_id;
	@attr('number') limit;
}
