import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { API_URLS, FIELD_LEVEL, TRAINING_STATUS } from 'freshservice/constants/admin/tfs-constants';

export default class TFSFieldConfigComponent extends Component {
	@service fetch;
	@service flashMessages;
	@service intl;

	@tracked toggleValue = this.args.field.tfs_config.checked;

	get isDisabled() {
		const { field, checkedFieldsCount, checkedFieldsLimit } = this.args;
		// only custom fields are disabled if limit is reached
		const shouldDisableForMaxLimit = !field.default_field && !this.toggleValue && (checkedFieldsCount >= checkedFieldsLimit);
		return field.tfs_config.disabled || shouldDisableForMaxLimit;
	}

	get level2Label() {
		const field = this.args.field.nested_fields?.find(field => field.level === FIELD_LEVEL.TWO);
		return field ? field.label : null;
	}

	get level3Label() {
		const field = this.args.field.nested_fields?.find(field => field.level === FIELD_LEVEL.THREE);
		return field ? field.label : null;
	}

	get trainingStatusMsg() {
		const { training_status } = this.args.field.tfs_config;
		if (this.isToggledOffState || this.args.showInProgressMsg) return null;

		const messages = {
			[TRAINING_STATUS.IN_PROGRESS]: {
				label: this.intl.t('fs.tfs.config.training_status.in_progress.label'),
				tooltip: this.intl.t('fs.tfs.config.training_status.in_progress.tooltip')
			},
			[TRAINING_STATUS.FAILED]: {
				label: this.intl.t('fs.tfs.config.training_status.failed.label'),
				tooltip: this.intl.t('fs.tfs.config.training_status.failed.tooltip')
			}
		};

		if (training_status === null) {
			// training_status remains null till it is picked up by ML side for training
			return messages[TRAINING_STATUS.IN_PROGRESS];
		}

		return messages[training_status] || null;
	}

	get fieldLabelClass() {
		return this.trainingStatusMsg ? 'tag-field-name' : 'complete-field-name';
	}

	get containerClass() {
		const { default_field } = this.args.field;
		let className = 'fields-container';
		if (!default_field) {
			className += ' tfs-config-custom-field';
		}
		if (this.trainingStatusMsg) {
			className += ' not-complete-field'
		}
		return className;
	}

	get isToggledOffState() {
		const { checked } = this.args.field.tfs_config;
		return !checked;
	}

	@(task(function*(value) {
		const { updateCheckedFieldsCount, checkedFieldsCount, field } = this.args;
		const { default_field, id } = field.tfs_config;
		const fieldKey = default_field ? 'field' : 'custom_field';
		const options = {
			method: 'put',
			body: {
				[fieldKey]: id,
				checked: value
			}
		};
		try {
			this.updateToggleValue(!this.toggleValue);
			yield this.fetch.request(API_URLS.TOGGLE_FIELD_URL, options);
			if (!default_field) {
				updateCheckedFieldsCount(value ? checkedFieldsCount + 1 : checkedFieldsCount - 1);
			}
		} catch (error) {
			this.updateToggleValue(!this.toggleValue);
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop()) toggleTFSField;

	@action
	updateToggleValue(value) {
		this.toggleValue = value;
	}

	@action
	toggleField(value) {
		this.toggleTFSField.perform(value);
	}
}
