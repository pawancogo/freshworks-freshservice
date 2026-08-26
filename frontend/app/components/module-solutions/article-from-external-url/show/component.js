import classic from 'ember-classic-decorator';
import { tagName } from '@ember-decorators/component';
import Component from '@ember/component';
import { action } from '@ember/object';
import { alias } from '@ember/object/computed';
import { inject as service } from '@ember/service';

@classic
@tagName('')
export default class Show extends Component {
	@service solutions;
	@service currentAccount;
	@alias('solutions.model') model;

	init() {
		super.init(...arguments);
		this.setProperties({
			'model': this.formModel,
			'model.isArticleFromExternalUrl': true
		});
	}

	get hasDataRecovery() {
		return this.currentAccount.hasTempFeature('er_solution_soft_delete');
	}

	willDestroyElement() {
		super.willDestroyElement(...arguments);
	}

	@action
	editArticle() {
		this.updateModal("showArticle", false);
	}

	@action
	deleteArticle() {
		this.updateModal("deleteArticleModal", true);
	}
}
