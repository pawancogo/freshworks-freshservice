import Service from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { set } from '@ember/object';
/**
 * class GatewayService
 *
 * Used by external entities to set states into Ember
 * (Ex: pjax from legacy code, shortcuts toggle)
 */
export default class GatewayService extends Service {
	@service currentUser;

	setKeyboardShortcutsState(value) {
		set(this.currentUser, 'preferences', {
			...this.currentUser.preferences,
			shortcuts_enabled: value,
		});
	}

	@tracked refreshComponent = true;
}
