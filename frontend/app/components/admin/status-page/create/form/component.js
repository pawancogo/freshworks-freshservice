import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';

import translatePaths from 'freshservice/utils/translate-path-value';
import { CREATE_FORM_SCHEMA } from 'freshservice/constants/admin/status-page/create';
import { getStatusPageDomainSuffix } from 'freshservice/utils/status-page/create';

export default class AdminStatusPageCreateFormComponent extends Component {
	@service intl;
	@service currentAccount;
	@service router;

	formSchema = null;

	constructor() {
		super(...arguments);
		this.setFormSchema();
	}

	get wsHasStatusPages() {
		// Access count from router's current route query params
		const count = Number(this.router.currentRoute?.queryParams?.count);
		return count >= 1;
	}
	
	get isReactPage() {
		return this.wsHasStatusPages;
	}
	
	get isLegacyRoute() {
		return !this.wsHasStatusPages;
	}

	get cancelRoute() {
		const workspaceId = this.currentAccount.currentWorkspaceId;
	
		return this.wsHasStatusPages
			? `/b/ws/${workspaceId}/admin/status-pages`
			: `/ws/${workspaceId}/admin/home`;
	}

	@action
	handleCancelClick(event) {
		event?.preventDefault();
		// Rollback model changes before navigation
		if (this.args.model && this.args.model.hasDirtyAttributes) {
			if (this.args.model.isNew) {
				this.args.model.deleteRecord();
			} else {
				this.args.model.rollbackAttributes();
			}
		}
	}

	setFormSchema() {
		const formSchema = translatePaths(CREATE_FORM_SCHEMA, this.intl);
		formSchema.fields = formSchema.fields.reduce((filteredFields, field) => {
			if (field.name === 'domain') {
				field.fieldOptions = {
					prefixValue: '',
					suffixValue: getStatusPageDomainSuffix(
						this.currentAccount.full_domain
					),
				};
			}
			filteredFields.push(field);
			return filteredFields;
		}, []);
		this.formSchema = formSchema;
	}
}
