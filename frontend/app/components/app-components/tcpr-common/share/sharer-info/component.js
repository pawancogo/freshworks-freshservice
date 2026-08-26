import Component from '@glimmer/component';

import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';

export default class AppComponentsTcprCommonShareSharerInfoComponent extends Component {
	@service intl;
	@service currentUser;
	@service flashMessages;
	@service shareableEntity;

	get sharer() {
		return this.args.sharer;
	}
	get parentModel() {
		return this.args.parentModel;
	}

	get canRemoveSharer() {
		return this.shareableEntity.canRemoveSharer(this.parentModel, this.args.moduleName);
	}

	get notificationIcon() {
		return this.sharer.emailSubscription ? 'mute-notification-on' : 'mute-notification-off'
	}

	get canShowNotificationToggler() {
		return this.currentUser.userId === +this.sharer.id;
	}

	get notificationTogglerHint() {
		let baseKey = 'fs.common.shared_entity.share_action.email_notification'
		let i18nKey = this.sharer.emailSubscription ? `${baseKey}.turn_off_hint` : `${baseKey}.turn_on_hint`;
		return this.intl.t(i18nKey)
	}

	@task(function* () {
		try {
			yield this.args.removeSharer(this.sharer);
		} catch {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).restartable() removeSharer;
}
