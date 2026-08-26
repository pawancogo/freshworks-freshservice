import Model, { attr } from '@ember-data/model';

import { computed } from '@ember/object';
import { memberAction } from 'ember-api-actions';
import { validator, buildValidations } from 'ember-cp-validations';
import { inject as service } from '@ember/service';

import { MODULE_VIEW_VISIBILITY } from 'freshservice/constants/module-view';

const NAME_MAX_LENGTH = 255;

const nameErrorMsg = function() {
	let { intl } = this.model;
	return intl.t('fs.validation.max_length_validation', {max_length: NAME_MAX_LENGTH});
};

const Validations = buildValidations({
	name: {
		validators: [
			validator('presence', true),
			validator('length', { 
				min: 1, 
				max: NAME_MAX_LENGTH,
				message: nameErrorMsg
			}),
		]
	},
	groupId: validator('presence', {
		presence: computed('model.visibility', function () {
			return +this.model.visibility === MODULE_VIEW_VISIBILITY.GROUP_AGENTS;
		})
	})
});

export default class ModuleViewModel extends Model.extend(Validations) {
	@service intl;

	@attr('date', { readOnly: true }) createdAt;
	@attr('date', { readOnly: true }) updatedAt;

	@attr('string') name;
	@attr('boolean') default;
	@attr('boolean') hidden;
	@attr('boolean') editable;
	@attr('number') userId; // TODO: Should default to the current agent
	@attr('string') groupId; // TODO: Should default to the current agent's group

	@attr('number') workspaceId;

	@attr('string', {
		defaultValue() {
			return String(MODULE_VIEW_VISIBILITY.ONLY_ME);
		},
	})
	visibility;

	@attr([]) queryHash;
	@attr({}) advancedQueryHash;

	@attr('string', {
		defaultValue() {
			return 'created_at';
		},
	})
	orderBy;

	@attr('string', {
		defaultValue() {
			return 'desc';
		},
	})
	orderType;

	star = memberAction({ path: 'star' });
	unstar = memberAction({ path: 'unstar' });
}
