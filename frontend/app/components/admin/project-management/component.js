import Component from "@glimmer/component";
import {inject as service} from '@ember/service';
import {MODULE_URLS} from 'freshservice/utils/common';

export default class AdminProjectManagementComponent extends Component {
	@service currentUser;
	@service currentAccount;
    @service intl;

	adminHomeUrl = `/${MODULE_URLS.admin_home}`;

	constructor() {
		super(...arguments);
	}

    get breadcrumbs() {
        return [{
            title: this.args.headerTitle,
            testId: 'project-management-title'
        }];
    }
}
