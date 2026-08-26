import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';


import { SUPPORT_ARTICLE_LINKS } from 'freshservice/constants/admin/itom/oncall-schedules';

export default class AdminItomOCSEscalationPoliciesShowComponent extends Component {

	supportArticleLink = SUPPORT_ARTICLE_LINKS;

	@service intl;
	@service currentUser;
	@service router;

	@reads('args.model') model;
	@reads('args.model.schedule') schedule;
	@tracked isDeleteModalOpen = false;
	@tracked isInvalidPhWarningModalActive;
	@tracked transitionRoute = null;
	@tracked showCancelDialog = false;

	get hasManageAbility() {
		return this.currentUser.hasAbility('manage_schedules');
	}

	get breadcrumbs() {
		return [
			{
			  title: this.intl.t("fs.oncall_schedule.title"),
			  testId: 'oncall-schedule-title',
			  linkToPjax: {
				transitionTo: {
				  name: "admin.itom.oncall-schedules.index"
				}
			  }
			},
			{
				title: this.schedule.get('name'),
				testId: "go-to-alerts-list-page",
				linkToPjax: {
					transitionTo: {
						name: "admin.itom.oncall-schedules.show",
						models: this.schedule.get('id')
					}
				}
			},
			{
				title: this.title,
				testId: 'oncall-schedule-ep-title'
			}
		];
	}

	get title() {
		return this.model.isNew
			? this.intl.t('fs.oncall_schedule.ep.create')
			: this.model.name;
	}

	constructor() {
		super(...arguments);
		this.router.on('routeWillChange', this, this.willTransition);
	}

	@action
	willTransition(transition) {
		if (this.transitionRoute) {
			return true;
		}
		if (this.model.hasDirtyAttributes && !this.model.isDeleted && transition.to.name !== transition.from?.name) {
			this.showCancelDialog = true;
			this.transitionRoute = transition.to.name;
			transition.abort();
		}
	}

	@action
	rollbackModelAttributes() {
		this.model.rollbackAttributes();
		this.router.transitionTo(this.transitionRoute);
	}

	@action
	cancelTransition() {
		this.transitionRoute = null;
	}

	@action
	onUpdateDeleteSuccess() {
		this.isDeleteModalOpen = false;
		this.transitionRoute = 'admin.itom.oncall-schedules.show';
		this.router.transitionTo(this.transitionRoute, this.args.model.schedule.get('id'));
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.model.rollbackAttributes();
		this.router.off('routeWillChange', this, this.willTransition);
	}

}
