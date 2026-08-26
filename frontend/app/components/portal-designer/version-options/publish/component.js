import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import PAGE_SWITCHER_SECTIONS from 'freshservice/constants/portal-designer/pages';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { SUPPORT_ARTICLE_LINK } from 'freshservice/constants/portal-designer';

export default class PublishComponent extends Component {
	@service intl;
	@service store;
	@service flashMessages;
	@service('portal-builder') builder;
	supportArticleLink = SUPPORT_ARTICLE_LINK;
	publishModal = {
		@tracked submitDisabled: true
	}
	get v1mspEnabled(){
		return this.builder.currentModel.supportV1mspEnabled;
	}
	get isSubmitDisabled(){
		return this.isTryItOut && this.publishModal.submitDisabled;
	}
	get isTryItOut(){
		return this.builder.currentModel.tryItOut;
	}

	@action
	toggleSubmit(obj, prop, value) {
		this.publishModal.submitDisabled = !value;
	}

	@action
	publishPortal() {
		this.builder.publishPortal.perform();
		this.args.togglePublishModal();
	}
}