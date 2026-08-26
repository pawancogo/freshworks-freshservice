import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { action, set } from '@ember/object';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';
import {
  ALERT_RULE_ACTION_CHOICES, AMS_TICKET_TYPES,
  ALERT_RULE_ACTION_INCIDENT_FORM, DELAY_TIMER_LIMITS,
  ALERT_RULE_ACTION_CHOICES_OLD
} from 'freshservice/constants/ams/alert-rule';
import translatePaths from 'freshservice/utils/translate-path-value';

const MI_ACTION_VALUE = 'major_incident';
export default class AdminItomAlertActionsComponent extends Component {

  delayTimerLimits = DELAY_TIMER_LIMITS;

  @service intl;
  @service currentAccount;
  @service('alerts') alertsService;

  @tracked selectedChoice;

  @reads('args.model') alertRuleModel;

  get placeholderModules() {
    return this.currentAccount.isD42Enabled ? ['alert_rules_alert_d42'] : ['alert_rules_alert'];
  }

/**
 * Returns the action form based on the value of `isMIMImpactOnAMSEnabled`.
 * If it is enabled, then it returns the `ALERT_RULE_ACTION_CHOICES` array which has the "Create major incident" option.
 * Otherwise, it returns the `ALERT_RULE_ACTION_CHOICES_OLD` array which has only 2 options.
 * @returns {Array} The action form array.
 */
	get actionForm() {
		let finalActionForm = ALERT_RULE_ACTION_CHOICES_OLD;
    if (this.isMIMImpactOnAMSEnabled) {
			// If true, set finalActionForm to ALERT_RULE_ACTION_CHOICES
			finalActionForm = ALERT_RULE_ACTION_CHOICES;

			// Modify the isTicketTypeDisabled property of each choice in the finalActionForm array based on the ticket enable status for the current workspace
			finalActionForm.fieldChoices = finalActionForm.fieldChoices.map((choice) => {
				set(choice, 'isTicketTypeDisabled', this.isTicketTypeDisabled(choice.value));
				return choice;
			});
		}
		translatePaths(finalActionForm, this.intl);
		return finalActionForm;
	}

  get isMIMImpactOnAMSEnabled(){
    return this.currentAccount.hasFeature('major_incident');
  }

  get alertsSelected() {
    return this.selectedChoice.value == 'alerts';
  }

	get isAlertActionsDisabled(){
		return this.alertsService.isWFAEnabled;
	}

  get dropDownChoices() {
    return this.actionForm.fieldChoices.filter( (ele) => {
      return ele.value !== this.selectedChoice.value;
    });
  }

  get showTimer(){
    return !this.alertsSelected
  }

  get delayTimerContent(){
    const translatedDelayTimerText = this.intl.t('fs.ams.rules.form.actions.desc', { separator: '|' }).split('|');
    return {
      textPrefix: translatedDelayTimerText[0],
      text: translatedDelayTimerText[1],
      textSuffix: translatedDelayTimerText[2]
    }
  }

  get showPlaceholderBtn(){
    return !this.alertsSelected;
  }

  get isIncidentTypeDisabled() {
    return !this.currentAccount.isCurrentWsIncidentEnabled();
  }

  get isMajorIncidentTypeDisabled() {
    return !this.currentAccount.isCurrentWsMajorIncidentEnabled();
  }

  updateModel(newObj) {
    this.args.onUpdateModel?.('actions', newObj);
  }

  setSelectedChoice() {
    let fieldName = this.actionForm.defaultChoice;
    if(this.alertRuleModel.actions.mark_as_resolved) {
      fieldName = 'alerts';
    } else if(this.alertRuleModel.actions.ticket_type === AMS_TICKET_TYPES.MAJOR_INCIDENT) {
      fieldName = MI_ACTION_VALUE;
    }
    this.selectedChoice = this.actionForm.fieldChoices.find(ele => ele.value === fieldName);
  }


  isTicketTypeDisabled(type) {
    if(type === 'incidents'){
      return this.isIncidentTypeDisabled
    } else if(type === 'major_incident'){
      return this.isIncidentTypeDisabled || this.isMajorIncidentTypeDisabled
    }
  }

  constructor() {
    super(...arguments);
    this.setSelectedChoice();
  }

  @action
  onUpdateAction(actionChoice){
    let obj = {};
    if(actionChoice.value === 'alerts'){
      obj =  ALERT_RULE_ACTION_INCIDENT_FORM.fieldChoices.reduce((acc, ele) => {
        acc[ele.value] = ele.defaultValue;
        if(ele.nested_fields) {
          acc = ele.nested_fields.reduce((accNested, eleNested) => {
            accNested[eleNested.value] = eleNested.defaultValue;
            return accNested;
          }, acc)
        }
        return acc;
      }, {});
      obj.mark_as_resolved = true;
    } else if(actionChoice.value === 'incidents') {
      obj = { mark_as_resolved: false , ticket_type: AMS_TICKET_TYPES.INCIDENT};
    } else if(actionChoice.value === 'major_incident') {
      obj = { mark_as_resolved: false, ticket_type: AMS_TICKET_TYPES.MAJOR_INCIDENT };
    }
    this.updateModel(obj)

    set(this, "selectedChoice", actionChoice);
  }

  @action
	onUpdateDelayTimer(model, fieldName, value) {
		model[fieldName] = value ;
		set(model, fieldName, value);
	}

  @action
  onUpdateModel(actions){
    this.updateModel(actions)
  }
}
