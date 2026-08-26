import Component from '@glimmer/component';
import { ENTITY_TYPES } from 'freshservice/constants/devops';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { pluralize } from 'ember-inflector';
import { inject as service } from '@ember/service';

export default class ViewMoreListComponent extends Component {
	entityTypes = ENTITY_TYPES;
	activeTabIndex = this.entityTypes.findIndex(
		(item) => item.model === this.args.entityType
	);

	@tracked showDissociateModal = false;
	@tracked itemToDelete;
	@tracked selectedEntity;

	@service intl;
	@service store;
	@service fetch;
	@service router;

	get params() {
		let route = this.router?.currentRoute;
		let isIframe = route?.queryParams?.iframe;
		return isIframe ? route?.queryParams : { iframe: isIframe, changeId: route?.parent?.params?.change_id }
	}

	@action
	onDissociateBtnClick(entity, item, e) {
		e.preventDefault();
		this.showDissociateModal = true;
		this.itemToDelete = item;
		this.selectedEntity = entity;
	}

	@action
	onDissociateCancel() {
		this.showDissociateModal = false;
	}

	@action
	dissociateItem() {
		const payload = { disassociate_ids: [Number(this.itemToDelete.id)] };
		const url = `changes/${this.params?.changeId}/${pluralize(
			this.selectedEntity.model
		)}/disassociate`;
		this.fetch
			.request(url, {
				method: 'POST',
				body: payload,
			})
			.then(() => {
				this.args.showToasterMsg(
					this.intl.t('fs.devops.dissociate_msg'),
					'success'
				);
				this.args.closeModal();
			})
			.catch(() => {
				this.args.showToasterMsg(
					this.intl.t('fs.errors.something_went_wrong'),
					'error'
				);
			})
			.finally(() => {
				this.showDissociateModal = false;
			});
	}
}
