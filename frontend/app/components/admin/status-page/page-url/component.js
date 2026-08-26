import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from "@ember/object";
import { reads } from 'macro-decorators';

export default class AdminStatusPagePageURLComponent extends Component {
	@reads('args.model') model;
	@service currentAccount;
	@service flashMessages;
	@service router;
	@service intl;

	@tracked showDeleteConfirmModal = false;

	get imageUrl(){
		return this.currentAccount.settings?.basicSettings?.logoLink || '/a/assets/images/status-page/default-logo.svg';
	}

	onDeleteStatusPageSuccess() {
		this.flashMessages.success(this.intl.t('fs.status_page.status_page_delete_success'));
		this.model.unloadRecord();
		// On Delete, redirect to React Status page list view
		// Show flash message in the React Status page list view
		this.router.transitionTo('admin.status-pages.index', {
			queryParams: {
				transition_from: 'status_page_deleted',
			}
		});
	}

	@action
	async deleteStatusPage() {
		await this.model.destroyRecord().then(()=> {
			this.onDeleteStatusPageSuccess();
			this.showDeleteConfirmModal = false;
		})
		.catch((response) => {
			if(response?.errors[0]?.accepted){
				this.onDeleteStatusPageSuccess();
			}
			else{
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			}
			this.showDeleteConfirmModal = false;
		})
	}
}
