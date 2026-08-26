import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { A } from '@ember/array';
import { IMPORT_EXPORT_SUPPORT_LINK } from 'freshservice/constants/devops';

export default class AdminDevopsImportRecipeModelComponents extends Component {
	@service fetch;
	@service flashMessages;
	@service intl;

	@tracked attachments = A([]);

	howToImportRecipeLink = IMPORT_EXPORT_SUPPORT_LINK;

	get availableRecipeCount() {
		return this.args.maxRecipeLength - this.args.recipesLength;
	}

	get disableImportSubmit() {
		return (
			this.availableRecipeCount === 0 ||
			this.attachments.length === 0 ||
			this.onSubmitRecipeImport.isRunning ||
			this.attachments?.isAny('taskInstance.isRunning') ||
			this.attachments?.filter((file) => file.limitError || !file.id).length
		);
	}

	@action
	onFileSelected(selectedFiles) {
		selectedFiles.map((item) => {
			this.attachments.pushObject(item);
		});
	}

	@action
	deleteAttachment(targetFile) {
		this.attachments.removeObject(targetFile);
	}

	@(task(function* () {
		yield this.fetch
			.request('devops-platform/recipes/import', {
				method: 'POST',
				body: {
					file_path: this.attachments[0].attachmentUrl,
					installed_application_id: this.args.installedApplicationId,
					attachment_id: parseInt(this.attachments[0].id)
				},
			})
			.then(() => {
				this.args.onCloseAction();
				this.flashMessages.info(this.intl.t('fs.devops.import_successfully_started'));
			})
			.catch((err) => {
				const errorCode = err.errors?.[0].code;
				this.flashMessages.danger(this.intl.t( errorCode ? `fs.devops.exceptions.${errorCode}` : 'fs.errors.something_went_wrong'));
			});
	}).drop())
	onSubmitRecipeImport;
}
