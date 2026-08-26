import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { isArray } from '@ember/array';
import { action } from '@ember/object';
import { URLS } from 'freshservice/constants/app-constants';
import ENV from 'freshservice/config/environment';
import { getDataFromAlert } from 'freshservice/utils/modules/ams/alert';
import { INCIDENT_TYPES } from 'freshservice/constants/ams/common';

export default class ModuleAmsAssociateIncidentModalComponent extends Component {
	linkToFormFields = null;

	@service intl;
	@service currentAccount;
	@service currentUser;
	@service('alerts') alertService;

	@tracked associationType= 'existing-incident';
	@tracked isExistingIncident = true;

	get hasNoCreateMIAccess() {
		return this.incidentType === INCIDENT_TYPES.MAJOR_INCIDENT.text && !this.currentUser.hasAbility('mi_create', getDataFromAlert(this.args.model, 'workspaceId'));
	}

	get incidentType() {
		return getDataFromAlert(this.args.model , 'incidentType')
	}

	get incidentLabels(){
		return {
			'existingIncident': `fs.ams.bulk_actions.existing_${this.incidentType}`,
			'newIncident': `fs.ams.bulk_actions.new_${this.incidentType}`
		}
	}

	get modalTitle(){
		return this.args.title || `fs.ams.bulk_actions.associate_${this.incidentType}`;
	}

	get isIncDisabledForAlerts() {
		const isWsAllowedAlert = (alert) => this.currentAccount.incidentEnabledWorkspaces?.includes(+alert.get('workspaceId'));
		const alerts = this.args.model;
		return isArray(alerts) ? !alerts.every((row) => isWsAllowedAlert(row)) : !isWsAllowedAlert(alerts);
	}

	get incidentDisabledMsg() {
		const msgType = this.incidentType === INCIDENT_TYPES.MAJOR_INCIDENT.text ? '_mi':'';
		return isArray(this.args.model)
		? this.intl.t(`fs.ams.workspace.associate_message_bulk${msgType}`)
		: this.intl.t(`fs.ams.workspace.associate_message${msgType}`, {
			ticket_attr : 'class="channel-link" target="_blank" rel="noopener noreferrer" href=' + this.linkToFormFields
		})
	}

	get isNewMICreationDisabled() {
		if (!this.alertService.isMIMImpactsEnabled) {
      return false;
    }
    const alerts = isArray(this.args.model) ? this.args.model : [this.args.model];
    return !alerts.every((alert) => {
			const workspaceId = alert.get ? alert.get('workspaceId') : alert.workspaceId;
			return this.currentAccount.isMajorIncidentEnabledWorkspace(workspaceId);
    });
	}

	get isNewIncidentCreationDisabled() {
		return this.isIncDisabledForAlerts || (this.incidentType === INCIDENT_TYPES.MAJOR_INCIDENT.text && !this.hasNoCreateMIAccess && this.isNewMICreationDisabled);
	}

	constructor() {
		super(...arguments);
		this.linkToFormFields = `${ENV.workspacePath}${this.args.model?.workspaceId}/${URLS.FORM_FIELD_URL}`;
	}

	@action
	setDefaultType() {
		this.associationType = 'existing-incident';
	}

	@action
	onIncidentTypeChange(value) {
		this.isExistingIncident = value;
		this.associationType = value ? 'existing-incident' : 'new-incident';
	}
}
