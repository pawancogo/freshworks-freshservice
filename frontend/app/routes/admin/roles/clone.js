import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { set, get } from '@ember/object';
import { task } from 'ember-concurrency';

export default class CloneRoleRoute extends Route {
	@service currentAccount;
	@service intl;
	@service flashMessages;
	@service router;

	@(task(function* (id) {
		let role;
		try {
			role = yield this.store.findRecord('role', id);
			role = yield role.copy(true, {
				ignoreAttributes: [
					'id',
					'createdAt',
					'updatedAt'
				]
			});
			set(role, 'name', `${this.intl.t('fs.common.copy_of')} ${get(role, 'name')}`);
		} catch {
			get(this, 'flashMessages').danger(get(this, 'intl').t('fs.errors.generic_error'));
			get(this,'router').transitionTo('admin.roles.index');
		}
		return role;
	}))
	cloneRole;

	async model(params) {
		const role = await this.cloneRole.perform(params.role_id);
		return role;
	}
}
