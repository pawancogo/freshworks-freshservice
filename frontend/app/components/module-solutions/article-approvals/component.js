import Component from '@ember/component';
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { alias } from '@ember/object/computed';
import { get } from '@ember/object';
import { getOwner } from '@ember/application';

const APPROVED = 1;

export default Component.extend({
	currentUser: service(),
	router: service(),
	fetch: service(),
	intl: service(),
	flashMessages: service(),
	currentUserId: alias('currentUser.userId'),

	approveArticleTask: task(function* (article, approval) {

		let articleStatusObj = { approval_status: APPROVED };

		get(this, 'fetch').request(`solutions/articles/${article.id}/approvals/${approval.id}`, {
			method: 'PUT',
			body: articleStatusObj
		}).then(() => {

			const currentRouteName = this.router.currentRouteName;

			if(currentRouteName) {
				getOwner(this).lookup("route:solutions.index.approvals").refresh();
			}

			get(this, 'flashMessages').success(get(this, 'intl').t('fs.common.approval.messages.approver_approved'));

		}).catch(() => {

			 get(this, 'flashMessages').danger(get(this, 'intl').t('fs.errors.something_went_wrong'));

		});

	}).drop()
});
