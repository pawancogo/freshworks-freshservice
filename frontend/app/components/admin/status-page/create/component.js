import Component from "@glimmer/component";
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';
import { CREATE_SERVICE_COMPONENTS } from 'freshservice/constants/admin/status-page/preview';
import { HTTP_STATUS_CODES } from "freshservice/constants/http-status-codes";
import { STATUS_PAGES_ROUTES } from 'freshservice/constants/admin/status-page/common';
import { buildStatusPageBreadcrumbs, transitionToStatusPageRoute } from 'freshservice/utils/modules/status-page/common';

export default class AdminStatusPageCreateComponent extends Component {
	serviceComponents = null;

	@service intl;
	@service store;
	@service router;
	@service flashMessages;
	@service currentAccount;

	@reads('args.model') model;
	@reads('router.currentRoute.name') currentRouteName;


	constructor() {
		super(...arguments);
		this.serviceComponents = CREATE_SERVICE_COMPONENTS.map(component => ({
			...component,
			name: this.intl.t(component.name, {
				locale: 'en'
			})
		}));
	}

	get breadcrumbs() {
		return buildStatusPageBreadcrumbs(
			'CREATE',
			this.currentRouteName,
			this.intl,
			{
				workspaceId: this.currentAccount.currentWorkspaceId,
				statusPagesCount: this.router.currentRoute?.queryParams?.count,
			}
		);
	}

	onSaveSuccess() {
		this.flashMessages.success(this.intl.t('fs.status_page.create.success'));

		// on success, transition to the manage services page
		transitionToStatusPageRoute(this.router, STATUS_PAGES_ROUTES.MANAGE, { statusPageId: this.model.id });
	}

	onSaveFailure(error) {
		let errorMessageKey = this.intl.t('fs.errors.something_went_wrong');
		this.flashMessages.clearMessages();
		const validationError = error?.errors?.[0]?.detail;
		// in case of 500, our BE is not sending any errors attr in the response as expected by ember, hence added the object check
		if (validationError && typeof validationError === 'object') {
			errorMessageKey = this.intl.t(`fs.status_page.errors.${validationError.field}.${validationError.code}`);
		}
		let code = error?.errors?.[0]?.code;
		if (!(code === HTTP_STATUS_CODES.NotFound)) {
      this.flashMessages.danger(errorMessageKey);
		}
	}

	@action
	saveStatusPage() {
		let {
			hasDirtyAttributes = false,
			validations: { isValid = false }
		} = this.model;
		if (hasDirtyAttributes && isValid) {
			this.model.name = this.model.name.trim();
			this.model.domain = this.model.domain.trim();
			return this.model
				.save({
					adapterOptions: {
						excludeComponents: true
					}
				})
				.then(this.onSaveSuccess.bind(this))
				.catch(this.onSaveFailure.bind(this));
		}
	}

	willDestroy() {
		if(this.model.isNew) {
			this.model.unloadRecord();
		}
		super.willDestroy(...arguments);
	}

}
