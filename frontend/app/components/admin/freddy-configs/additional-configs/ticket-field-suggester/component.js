import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { URLS } from 'freshservice/constants/ticket';
import { FIELD_NAME_ALIAS } from 'freshservice/constants/module-view';
import { API_URLS } from 'freshservice/constants/admin/tfs-constants';
import { TRAINING_STATUS, TFS_ARTICLE_LINK, TFS_V2_FLAG, CATEGORY_FIELDS, TFS_CUSTOM_FIELDS_FLAG } from 'freshservice/constants/admin/tfs-constants';

export default class FreddyConfigsTFSComponent extends Component {
	@service fetch;
	@service flashMessages;
	@service currentAccount;
	@service intl;

	@tracked isConfigSliderOpen = false;
	@tracked isLoading = false;
	@tracked fields = [];
	@tracked checkedFieldsCount; // count of checked custom fields in real time
	@tracked checkedFieldsLimit; // max allowed custom fields to be enabled
	@tracked isConfigBtnDisplayed = this.currentAccount.isTfsEnabled;

	solutionArticle = TFS_ARTICLE_LINK;
	bindOnTfsToggle = this.onTfsToggle.bind(this);

	constructor() {
		super(...arguments);
		// event listener for the custom event when the TFS is toggled on
		document.addEventListener('tfsToggleEvent', this.bindOnTfsToggle);
	}

	willDestroy() {
		super.willDestroy(...arguments);
		document.removeEventListener('tfsToggleEvent', this.bindOnTfsToggle);
	}

	@action
	onTfsToggle(event) {
		const state = event.detail.state;
		this.isConfigBtnDisplayed = state;
		if (state) {
			this.toggleConfigSlider();
		}
	}

	@action
	toggleConfigSlider() {
		this.isConfigSliderOpen = !this.isConfigSliderOpen;
		if (this.isConfigSliderOpen) {
			this.loadModelData.perform();
		}
	}

	@(task(function*() {
		this.isLoading = true;
		try {
			const [tfsFields, allFieldsResponse] = yield Promise.all([
				this.fetch.request(API_URLS.FETCH_FIELDS_URL, {}),
				this.fetch.request(URLS.TICKET_FORM_FIELDS, {}, true)
			]);
			const allFields = yield allFieldsResponse.json();
			this.checkedFieldsLimit = tfsFields.custom_fields_limit;
			this.fields = this.filterAndMergeFields(allFields.ticket_fields, tfsFields.fields);
			this.updateCheckedFieldsCount(this.checkedCustomFields.length);
		} catch (error) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			this.toggleConfigSlider();
		} finally {
			this.isLoading = false;
		}
	}).drop()) loadModelData;

	filterAndMergeFields(allFields, tfsFields) {
		const subCategoryField = tfsFields.find(tfsField => tfsField.id === CATEGORY_FIELDS.SUB_CATEGORY);
		const itemCategoryField = tfsFields.find(tfsField => tfsField.id === CATEGORY_FIELDS.ITEM_CATEGORY);
		return allFields.map(field => {
			// Check if there is a mapping in FIELD_NAME_ALIAS
			const mappedName = FIELD_NAME_ALIAS[field.name] || field.name;

			// Find matching field
			const matchingField = tfsFields.find(tfsField =>
				tfsField.id === mappedName && tfsField.default_field === field.default_field
			);

			// handle the migration case for category
			// category is shown enabled in v2 only if category, subcategory and item all three are enabled
			if (matchingField && matchingField.id === CATEGORY_FIELDS.CATEGORY && subCategoryField && itemCategoryField) {
				matchingField.checked = matchingField.checked && subCategoryField.checked && itemCategoryField.checked
			}

			// If a match is found, add field as `tfs_config`
			return matchingField
				? { ...field, tfs_config: matchingField }
				: null;
		}).filter(Boolean);
	}

	@action
	updateCheckedFieldsCount(count) {
		this.checkedFieldsCount = count;
	}

	get isTFSv2() {
		return this.currentAccount.hasTempFeature(TFS_V2_FLAG);
	}

	get uncheckedFields() {
		return this.fields.filter(field => !field.tfs_config.checked);
	}

	get checkedFields() {
		return this.fields.filter(field => field.tfs_config.checked);
	}

	get checkedCustomFields() {
		return this.checkedFields.filter(field => !field.default_field);
	}

	get showInProgressMsg() {
		return !this.fields.some(field => field.tfs_config.training_status === TRAINING_STATUS.COMPLETED);
	}

	get hasLimitReached() {
		return this.checkedFieldsCount >= this.checkedFieldsLimit;
	}

	get tabClass() {
		let baseClass = 'tfs-config-tabs';
		if (this.uncheckedFields.length === 0) {
			return `${baseClass} hide-config-tabs`;
		}
		return baseClass;
	}

	get isTfsCustomFieldEnabled() {
		return this.currentAccount.hasTempFeature(TFS_CUSTOM_FIELDS_FLAG);
	}

	get disabledTabTitle() {
		return this.isTfsCustomFieldEnabled ? this.intl.t('fs.tfs.config.other_fields') : this.intl.t('fs.common.disabled');
	}

}
