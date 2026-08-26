import Route from '@ember/routing/route';

export default class StatusPagesShowSecuritySettings extends Route {

	model(){
		return this.modelFor('admin.status-pages.show');
	}
}
