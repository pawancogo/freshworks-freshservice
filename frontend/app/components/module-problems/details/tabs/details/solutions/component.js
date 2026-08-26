import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';

import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { A } from '@ember/array';

import { task } from 'ember-concurrency';

import { SOLUTIONS_CONFIG, SOLUTION_BR_FIELD_NAMES } from 'freshservice/constants/problems/common';
import { MODULE_SOLUTION_FIELD_KEY } from 'freshservice/constants/common/planning-fields';
import { openUrl } from 'freshservice/utils/common';
import { getProblemSolutionsByType } from 'freshservice/utils/modules/problem';
import FieldState from 'freshservice/Class/field-state';
import { BR_DEFAULT_FIELD_STATE } from 'freshservice/constants/business-rule-executor';

export default class ModuleProblemsDetailsTabsDetailsSolutionsComponent extends Component {

	@tracked showSolutionModal;
	@tracked solutionType;
	@tracked solutionFields;
	@tracked solutionsConfig = this.hasBRSupport ? this.solutionFields : SOLUTIONS_CONFIG;

	@service intl;
	@service store;
	@service fetch;
	@service flashMessages;
	@service propertyForm;
	@service('problems') problemsService;

	getProblemSolutionsByType = getProblemSolutionsByType;
	hasBRSupport = this.problemsService.hasBRSupport;

	get hideSolutionFields() {
		if (!this.hasBRSupport) {
			return false;
		}

		const solutionFieldsRefs = Object.values(this.problemsService.dynamicNFSFields?.fields)
			.filter(({ stateType }) => stateType === MODULE_SOLUTION_FIELD_KEY.problem);

		return solutionFieldsRefs?.every(({ fieldState }) => fieldState.hidden);
	}

	constructor(){
		super(...arguments);

		if (this.hasBRSupport) {
			this.prepareSolutionFields();
		}
	}

	prepareSolutionFields() {
		// Construct for BR-supported Problem module
		let solutionFields = SOLUTIONS_CONFIG;

		if (solutionFields) {
			const setInitRefs = (field, { editable, hidden }) => {
				field = Object.assign(field, { editable, hidden }); // initial state refs
			};

			// Attaches `fieldState` as additional sub object on each solution-field config
			// to track ui states, to be controlled via BR externally
			const buildField = (field) => {
				// Map fieldName to BR condition name (what BRs use in conditions/actions)
				const brFieldName = SOLUTION_BR_FIELD_NAMES[field.fieldName];
				let fieldObj = {
					...field,
					name: brFieldName,
					stateType: MODULE_SOLUTION_FIELD_KEY.problem,
					modelPropertyPath: brFieldName
				};

				fieldObj.fieldState = new FieldState(); // field state change tracker

				setInitRefs(fieldObj, BR_DEFAULT_FIELD_STATE);
				this.saveFieldReference(fieldObj);

				return fieldObj;
			};

			this.solutionFields = solutionFields.map(buildField);
		}
	}

	saveFieldReference(solutionField) {
		if (this.problemsService.dynamicNFSFields?.setDynamicNFSFieldValue) {
			this.problemsService.dynamicNFSFields.setDynamicNFSFieldValue(solutionField);
		}
	}

	get problemArticles() {
		return this.args.model.articles;
	}
	
	get modalTriggerId() {
		return this.solutionType === 1 ? '.add-permanent-solution' : '.add-workaround';
	}

	get disableAddSolution() {
		return !this.args.permissions.solutions.show;
	}

	handleErrorMessages(errorResponse) {
		if (errorResponse?.errors?.[0]?.message) {
			this.flashMessages.danger(errorResponse.errors[0].message);
		} else {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}

	@action
	addSolution(config) {
		this.showSolutionModal = true;
		this.solutionType = config.articleTypeId; // 1 represents Permanent Solution, 2 represent Workaround Solution
	}

	@action
	editSolution(solutionId) {
		openUrl(`a/solutions/articles/${solutionId}/edit`, null, true);
	}

	@action
	triggerBusinessRuleExecution() {
		if (this.hasBRSupport) {
			this.propertyForm?.triggerBrExecution?.();
		}
	}

	@(task(function* (isLink, solution) {
		const solutionId = solution.id;
		if (solutionId) {
			yield this.fetch.request(`problems/${this.args.model.id}/solutions/${solutionId}`, {
				method: 'PUT',
				body: { type: isLink ? 'link': 'unlink' } })
				.then((solutionResp) => {
					let successMsg;
					this.showSolutionModal = false;
					if(isLink) {
						this.store.pushPayload(solutionResp);
						const linkedArticle = this.store.peekRecord('article', solutionResp.article.id);
						A(this.problemArticles).pushObject(linkedArticle);
						successMsg = A(this.solutionsConfig).findBy('articleTypeId', solutionResp.article.articleType)?.addSuccessMsg;
					} else {
						A(this.problemArticles).removeObject(solution);
						successMsg = A(this.solutionsConfig).findBy('articleTypeId', solution.articleType)?.detachSuccessMsg;
					}
					
					successMsg && this.flashMessages.success(this.intl.t(successMsg));
					this.triggerBusinessRuleExecution();
				})
				.catch((err) => this.handleErrorMessages(err));
		}
	}).drop()) linkOrUnlinkSolution;
}
