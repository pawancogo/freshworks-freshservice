import Model, { attr, belongsTo, hasMany } from '@ember-data/model';
import { memberAction } from 'ember-api-actions';
import { tracked } from '@glimmer/tracking';
import { validator, buildValidations } from 'ember-cp-validations';
import { fragment } from 'ember-data-model-fragments/attributes';
import { equal } from 'macro-decorators';
import { WORKSPACE_STATES, GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { CLIENT_STATES } from 'freshservice/constants/clients/common';
import { inject as service } from '@ember/service';

const Validations = buildValidations({
    name: {
        validators: [
            validator('presence', {
                presence: true,
                allowBlank: false
            }),
            validator('length', {
                min: 1,
                max: 100
            })
        ]
    },
    description: {
        validators: [
            validator('length', {
                max: 255
            })
        ]
    }
});

export default class WorkspaceModel extends Model.extend(Validations) {
    @service currentAccount
    @service intl;

    @tracked serverErrors = {};

    @attr('string') name;
    @attr('string') description;
    @attr('string') state;
    @attr('string') apiName;
    @attr('boolean') primary;
    @attr('boolean') restricted;
    @attr('boolean') deletableWorkspace;
    @attr('boolean') publishableWorkspace;
    @attr('boolean') businessWorkspace;
    @attr('boolean') approvalRequired;
    @attr('date', { readOnly: true }) createdAt;
		@attr('string') createdByName;
    @attr('string') templateType;
    @attr() workspaceLogo;
    @attr() agentIds;
    @attr('raw') emailSettings;
    @fragment('fragments/workspace/preferences') preferences;

    @equal('id', `${GLOBAL_WORKSPACE_DISPLAY_ID}`) isGlobal;
    @equal('state', WORKSPACE_STATES.ARCHIVED) isArchived;


    @attr('date') updatedAt;
    // displayId id applicable only for msp workspace
    @attr('string') displayId;
    @hasMany('location', { async: false }) locations;
    @hasMany('department', { async: false }) departments;
    @hasMany('requester', { async: false }) contacts;
	@attr() metadata;

    @attr() domain;
    // metadata fields
    @attr('number') portalId;
    @belongsTo('portal', { async: false }) portal;
    // primary contact (p_c_) prefix from fields api to make it unique
    @attr('string') pCFirstName;
    @attr('string') pCLastName;
    @attr('string') pCEmail;
    @attr('string') pCPhone;
    @attr() managers;
    @hasMany('portal', { async: false }) supportPortals;

    @fragment('fragments/workspace/custom-field', {
		defaultValue() {
			return {}
		}
	}) customFields;

    get displayName() {
        return this.state === CLIENT_STATES.inactive ? `${this.name} (${this.intl.t('fs.common.deactivated')})` : this.name;
    }

    get isITWorkspace() {
        return this.templateType === 'it';
    }

    get primaryLocationId() {
        return this.metadata?.location?.id;
    }

    get isBizAgentsRestricted() {
        return this.isITWorkspace;
    }

    get status() {
		return this.state;
	}

    adjacentItems = memberAction({
		path: 'adjacent_workspaces',
		type: 'GET',
		'urlType': 'findRecord'
	});
}
