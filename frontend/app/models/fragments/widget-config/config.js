import { attr } from '@ember-data/model';
import Fragment from 'ember-data-model-fragments/fragment';

export default class WidgetConfig extends Fragment.extend() {
	@attr('string') $type;
  @attr('string') label;
}
