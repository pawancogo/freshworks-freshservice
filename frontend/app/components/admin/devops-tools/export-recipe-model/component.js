import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { A } from '@ember/array';
import { IMPORT_EXPORT_SUPPORT_LINK } from 'freshservice/constants/devops';

export default class AdminDevopsExportRecipeModelComponents extends Component {
		@service fetch;
		@service flashMessages;
		@service intl;

		howToExportLink = IMPORT_EXPORT_SUPPORT_LINK;
		recipeNameLimit = 145;
		@tracked selectedRecipes = A([]);

		submitForExport = async function (data) {
			try {
				await this.fetch.request('devops-platform/recipes/export', {
					method: 'POST',
					body: data
				});
				this.args.onCloseAction();
				await this.flashMessages.info(this.intl.t('fs.devops.export_successfully_started'));
			} catch (err) {
				const errorCode = err.errors?.[0].code;
				this.flashMessages.danger(this.intl.t(errorCode ?	`fs.devops.exceptions.${errorCode}`: 'fs.errors.something_went_wrong'));
			}
		}

		get disableSubmit() {
			return this.selectedRecipes.length === 0 || this.onExportClick.isRunning;
		}

		get submitButtonText() {
			return this.intl.t(
				this.selectedRecipes.length === 0 ?
				'fs.devops.export_entity' :
				'fs.devops.export_button_with_count', { count: this.selectedRecipes.length }
			)
		}

		get isPartialSelected() {
			const isPartial = this.selectedRecipes.length !== 0
			&& this.selectedRecipes.length != this.args.recipes.length;
			return isPartial;
		}

		get isAllItemSelected() {
			const allSelected = this.selectedRecipes.length !== 0
			&& this.selectedRecipes.length === this.args.recipes.length;
			return allSelected;
		}

		toggleCheckboxItem({elemId, checked}) {
			if (!checked) {
				this.selectedRecipes = this.selectedRecipes.removeObject(elemId);
			} else {
				this.selectedRecipes.addObject(elemId);
			}
		}

		@action
		onSelectAll(event) {
			const checked = event.target.checked;
			this.args.recipes.forEach(element => {
				this.toggleCheckboxItem({
					elemId: element.id,
					checked
				});

				const elem = document.querySelector(`#export_recipes_${element.id}`)
				elem.checked = checked;
			});
		}

		@action
		onChange(id) {
			const elem = document.getElementById(`export_recipes_${id}`);
			const checked = elem.checked;
			this.toggleCheckboxItem({ elemId: id, checked });
		}

		@task(function* () {
			yield this.submitForExport({
				recipe_ids: Array.from(this.selectedRecipes),
				installed_application_id: this.args.installedApplicationId,
			});
		}).drop() onExportClick;
}
