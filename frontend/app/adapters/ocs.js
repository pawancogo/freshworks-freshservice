import { inject as service } from '@ember/service';
import MicroserviceAdapter from './microservice';

export default class OcsAdapter extends MicroserviceAdapter {
	@service router;

	microserviceModule = {
		name: 'oncall',
	};

	handleResponse() {
		return super.handleResponse(...arguments, {
			isRedirectRequired: this.isRedirectRequired()
		});
	}

	isRedirectRequired() {
		const routeName = this.router?.currentRouteName;
		if (routeName) {
			return routeName.startsWith('admin.itom.oncall-schedules');
		} else {
			const pathName = window.location.pathname;
			return pathName.includes('admin/itom/oncall-schedules');
		}
	}
}
