import { attr } from '@ember-data/model';
import Fragment from 'ember-data-model-fragments/fragment';

/***
 * Adding login policy as Fragment
 * as id(entrypoint_id) can be a null value(not supported to add as Ember model)
 */
export default class LoginPolicy extends Fragment {
	@attr('string') entrypoint_id;
	@attr('string') name;
	@attr('string') url;
}
