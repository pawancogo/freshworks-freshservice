import PcrStorageService from 'freshservice/services/pcr-storage';

import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { isEmpty, isPresent } from '@ember/utils';

import { MODULE_CONFIG } from 'freshservice/constants/problems/module-config';
import { getBRSupportedModules } from 'freshservice/constants/business-rule-executor';
import { MODULE_PLANNING_FIELD_KEY, MODULE_SOLUTION_FIELD_KEY } from 'freshservice/constants/common/planning-fields';
import { BR_FIELD_TO_ARTICLE_TYPE } from 'freshservice/constants/solutions/article';

import DynamicNonFormSchemaFields from 'freshservice/Class/dynamic-non-form-schema-fields';

/**
 * @extends PcrStorageService
 * @description
 * - All Storage (local or session) related operations are inherited from 'PcrStorageService'
 * - This service will contain only minor type of handlings
 */
export default class ProblemsService extends PcrStorageService {
	@service currentUser;
	@service currentAccount;
	@service store;

	// Added to track Opened dropdown to close when hover card opens
	listDropdown = null;
	legacyHasUnSavedFilter = false;

	// To close other subject hover card while SPACE is pressed
	subjectCellCard = null;

	@tracked isViewLoading = false;
	@tracked dynamicNFSFields;
	hasEmberProblemEnabled = true;

	get hasBRSupport() {
		return this.currentAccount.hasFeature('business_rules') && getBRSupportedModules(this.currentAccount).includes('problem');
	}

	// it will set listDropdown when dropdown opens and destroy when dropdown closes.
	set listDropdownValue(dropdown) {
		this.listDropdown = dropdown;
	}

	get subjectCellCardComponentRef() {
		return this.subjectCellCard;
	}

	// it will set subjectCellCard when subject cell opens and destroy when it closes.
	set subjectCellCardComponentRef(subjectCellRef) {
		this.subjectCellCard = subjectCellRef;
	}

	constructor() {
		super(...arguments);
		super.setModuleConfig(MODULE_CONFIG);

		if (this.hasBRSupport) {
			this._initializeDynamicNFSFields();
		}
	}

	// placeholder callback used in "tpcr/list" component for reload models flow
	updateHeaders() {}

	/**
	 * Get field value for Business Rule condition evaluation
	 * @param {Object} model - Problem model instance
	 * @param {string} fieldName - Field name (e.g., 'problem_cause', 'solution', 'workaround')
	 * @returns {string} Field value for BR evaluation
	 */
	getDynamicNFSFieldValue(model, fieldName) {
		const nfsField = this.dynamicNFSFields.fields[fieldName];
		const { stateType } = nfsField;

		// Handle problem planning fields (problem_cause, problem_impact, problem_symptom)
		if (stateType === MODULE_PLANNING_FIELD_KEY.problem) {
			const savedPlanningField = this.store
				.peekAll(MODULE_PLANNING_FIELD_KEY.problem)
				.find(({ problemId, name }) => problemId === model.displayId && name === fieldName);

			// If planning field content contains image alone, `descriptionText` will be empty, so set `null` explicitly to bypass BR custom error (FS-185091)
			if (isEmpty(savedPlanningField?.descriptionText) && isPresent(savedPlanningField?.description)) {
				return 'null';
			}

			return savedPlanningField?.descriptionText || '';
		}
		// Handle problem solution fields (solution, workaround)
		if (stateType === MODULE_SOLUTION_FIELD_KEY.problem) {
			const articles = model.articles?.toArray() || [];
			const articleType = BR_FIELD_TO_ARTICLE_TYPE[fieldName];

			if (articleType) {
				const hasArticle = articles.some(article => article.articleType === articleType);
				// Return 'null' to indicate the solution field has content for BR condition evaluation
				return hasArticle ? 'null' : '';
			}
		}
	}

	/**
	 * Initialize dynamic non-form schema fields for business rules support
	 */
	_initializeDynamicNFSFields() {
		this.dynamicNFSFields = new DynamicNonFormSchemaFields({
			getDynamicNFSFieldValue: this.getDynamicNFSFieldValue.bind(this)
		});
	}
}
