import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action, set } from '@ember/object';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';
import { STAKEHOLDER_SCHEMA, SUBSCRIBER_TYPES, SUBSCRIBER_FORM_TYPES, GROUP_NUMERIC_TYPE_MAP } from 'freshservice/constants/admin/status-page/subscriber';

// Stakeholder toggle for subscriber forms that confirms stakeholder promotion/demotion.
// Usage: <Admin::StatusPage::Subscribers::Form::ToggleStakeholder
//   @model={{this.model}}
//   @isStakeholder={{this.isStakeholderFromModel}}
//   @fieldOptions={{hash onToggle=(fn this.onStakeholderToggle)}} />
export default class ToggleStakeholderComponent extends Component {
	@service intl;

	@reads('args.model') model;
	@reads('args.fieldOptions.onToggle') onToggle;

	@tracked showConfirmDialog = false;
	@tracked _pendingValue = null;

	// Stores the original value before optimistic update so cancel can revert
	_originalValue = null;
	get isGroupModel() {
		return this.model?.constructor?.modelName === 'subscriber-group';
	}
	get schema() {
		if (this.isGroupModel) {
			return {
				...STAKEHOLDER_SCHEMA,
				titleKey: 'fs.status_page.subscribers.stakeholders.toggle.title_group',
			}
		}
		return STAKEHOLDER_SCHEMA;
	}

	get value() {
		if (this.isGroupModel) {
			return this.model?.type === GROUP_NUMERIC_TYPE_MAP[SUBSCRIBER_FORM_TYPES.STAKEHOLDER_GROUP];
		}
		return this.model?.isStakeholder ?? (this.model?.type === SUBSCRIBER_TYPES.STAKEHOLDER);
	}

	get confirmDescription() {
		return this._pendingValue
			? this.intl.t('fs.status_page.subscribers.stakeholders.toggle.confirm_promote')
			: this.intl.t('fs.status_page.subscribers.stakeholders.toggle.confirm_demote');
	}

	_applyStakeholderValue(isStakeholder) {
		set(this.model, 'isStakeholder', isStakeholder);
		if (this.isGroupModel) {
			const formType = isStakeholder ? SUBSCRIBER_FORM_TYPES.STAKEHOLDER_GROUP : SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP;
			set(this.model, 'type', GROUP_NUMERIC_TYPE_MAP[formType]);
		}
	}

	// UiToggleSwitch calls onchange(checked) with a single boolean.
	// We apply the change to the model immediately (optimistic update) so that
	// UiToggleSwitch sees the args.value === checked on the next run loop and
	// records the new previousValue. onToggleCancel can then revert the model
	// and UiToggleSwitch will re-sync to the original checked state.
	@action
	handleChange(value) {
		this._originalValue = this.model?.isStakeholder || this.model?.type === GROUP_NUMERIC_TYPE_MAP[SUBSCRIBER_FORM_TYPES.STAKEHOLDER_GROUP];
		this._applyStakeholderValue(value);
		this._pendingValue = value;
		this.showConfirmDialog = true;
	}

	@action
	onToggleConfirm() {
		this.onToggle?.(this._pendingValue);
		this.showConfirmDialog = false;
		this._pendingValue = null;
		this._originalValue = null;
	}

	@action
	onToggleCancel() {
		// Revert the optimistic model update so the toggle returns to its original state
		this._applyStakeholderValue(this._originalValue);
		this.showConfirmDialog = false;
		this._pendingValue = null;
		this._originalValue = null;
	}
}
