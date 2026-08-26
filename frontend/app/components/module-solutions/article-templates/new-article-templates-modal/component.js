import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

export default class ModuleSolutionsArticleTemplatesNewArticleTemplatesModalComponent extends Component {
	@service router;
	@service solutions;

	get props() {
		return {
			onClose: () => this.args.toggleModal(),
			isOpen: this.args.isOpen,
		};
	}

	@action
	eventLifecycleCallback() {
		// NoOp - no operation needed for this callback
	}

	@action
	messageCallback(message = {}) {
		if (message.action !== 'dataShared') return;

		const { payload: { templateData, type } } = message;
		if (type !== 'solutions') return;

		if (!templateData) return;

		this.solutions.setNewArticlePrefill({
			title: templateData.title,
			description: templateData.content,
			templateId: templateData.id
		});

		this.args.toggleModal();
		this.router.transitionTo('solutions.articles.new');
	}
}
