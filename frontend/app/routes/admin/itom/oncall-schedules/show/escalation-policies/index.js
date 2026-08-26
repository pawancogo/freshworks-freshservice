import Route from '@ember/routing/route';

export default class OnCallScheduleEscalationPolicyIndexRoute extends Route {

	redirect() {
		this.transitionTo('admin.itom.oncall-schedules.show', this.paramsFor('admin.itom.oncall-schedules.show').schedule_id);
	}

	buildRouteInfoMetadata() {
		return {activeTab: 'escalation-policies'};
	}
}
