import Component from '@glimmer/component';
import { tracked } from "@glimmer/tracking";
import { action, set } from '@ember/object';
import { inject as service } from '@ember/service';
import { schedule } from '@ember/runloop';
import { reads } from 'macro-decorators';
import { MODULE_URLS } from 'freshservice/utils/common';
import { AMS_ERROR_CODES, SUPPORT_ARTICLE_LINKS } from 'freshservice/constants/ams/common';
import { ALERT_RULE_CONDITION_CHOICES } from 'freshservice/constants/ams/alert-rule';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';
import { URLS as APP_URLS } from 'freshservice/constants/app-constants';
import { getIncidentsDisabledMsg } from 'freshservice/utils/ams-utils';

const AR_FLASH_MSG_PROPS = {
	timeout     : 4000,
	priority    : 100,
	sticky      : false,
	showProgress: true
};

/*
  Desc: Displays Alert Rule Configuration form
*/
export default class AdminItomAlertRuleComponent extends Component {
	@service router;
	@service flashMessages;
	@service store;
	@service intl;
	@service currentAccount;
	@service('alerts') alertsService;

	@reads('args.model.hasDirtyAttributes') enableSave;

	@tracked showError 					=	false;
	@tracked modalActive 				= false;
	@tracked deleteModalActive 	= false;
	@tracked cancelModalActive 	= false;
	@tracked selectedCondition;

	element 			= null;
	adminHomeUrl 	= MODULE_URLS.admin_home;
	learnMoreAlertAutomatorLink = SUPPORT_ARTICLE_LINKS.ALERT_AUTOMATOR;

	get showErrorName() {
		return this.showError && this.args.model.validations.attrs.name.isInvalid;
	}

	get isMIMImpactOnAMSEnabled(){
		return this.currentAccount.hasFeature('major_incident');
	}

	get showIncidentsInfoMsg() {
		return !(this.currentAccount.isCurrentWsIncidentEnabled() && this.currentAccount.isCurrentWsMajorIncidentEnabled());
	}

	get incidentsDisabledInfoMsg(){
		return getIncidentsDisabledMsg(this.intl, this.currentAccount,'fs.ams.workspace.alert_rules_banner_msgs.actions');
	}

	get isRulesUpdateDisabled(){
		return this.alertsService.isWFAEnabled;
	}

	get message_content(){
		let failure = this.intl.t('fs.ams.rules.failed');
		let success = (this.args.model.isNew) ?
			this.intl.t('fs.ams.rules.success') :
			this.intl.t('fs.ams.rules.updated');

		return {
			success: success,
			failure: failure
		};
	}

	get conditionsText() {
		const translatedConditionsText = this.intl.t('fs.ams.rules.conditions_desc_with_options', { operator: "|" }).split("|");
    return { prefix: translatedConditionsText[0],suffix: translatedConditionsText[1]};
  }

	get conditionCriteria() {
		return this.args.model.condition_match_criteria
	}

	get mapAlertRuleCondition(){
		return this.conditionsList.find(
			condition => condition.value === this.conditionCriteria
		)
	}

    get breadcrumbs() {
        let items = [];
        if (this.isRulesUpdateDisabled) {
            items.push(
                {
                    title: this.intl.t("fs.ams.admin.alert_rules"),
                    testId: "admin-alert-rules",
                    linkToPjax: {
                        transitionTo: {
                            name: "admin.itom.alert-rules.index"
                        }
                    }
                },
                {
                    title: this.args.model.name,
                    testId: "admin-alert-rule"
                }
            );
            return items;
        }
        if (!this.isRulesUpdateDisabled) {
            if (this.args.model.isNew) {
                items.push(
                    {
                        title: this.intl.t("fs.ams.admin.alert_rules"),
                        testId: "admin-alert-rules",
                        linkToPjax: {
                            transitionTo: {
                                name: "admin.itom.alert-rules.index"
                            }
                        }
                    },
                    {
                        title: this.intl.t("fs.ams.admin.new_alert_rule"),
                        testId: "admin-new-alert-rule"
                    }
                );
                return items;
            } else {
                items.push(
                    {
                        title: this.intl.t("fs.ams.admin.alert_rules"),
                        testId: "admin-alert-rules",
                        linkToPjax: {
                            transitionTo: {
                                name: "admin.itom.alert-rules.index"
                            }
                        }
                    },
                    {
                        title: this.args.model.name,
                        testId: "admin-alert-rule"
                    }
                );
                return items;
            }
        }
        return items;
    }

	constructor(){
		super(...arguments);
		this.wsUrlPrefix = workspaceUrlPrefix();
		this.linkToFormFields = `/${this.wsUrlPrefix}${APP_URLS.FORM_FIELD_URL}`;
		this.conditionsList = ALERT_RULE_CONDITION_CHOICES(this.intl);
		this.selectedCondition = this.mapAlertRuleCondition;
	}

  setElement(container, args){
    let thisComponent = args[0];
    let elementName = args[1];
    set(thisComponent, elementName, container);
  }

	navigateToRulesList() {
		this.router.transitionTo('admin.itom.alert-rules.index')
	}

	validate() {
		let areIncidentRulesValid = this.args.model.incidentCreateRule.every(rule => rule.validations.isValid);
		return this.args.model.validations.isValid &&
			areIncidentRulesValid &&
			this.args.model.actions.validations.isValid;
	}

	saveModel() {
		let { success, failure } = this.message_content;

		this.args.model.save()
			.then(() => {
				this.navigateToRulesList();
				this.flashMessages.success(success, AR_FLASH_MSG_PROPS);
			})
			.catch((error) => {
				let duplicateNameError = error.errors && (error.errors[0].code === AMS_ERROR_CODES.NAME_ALREADY_EXISTS);
				if(duplicateNameError){
					this.flashMessages.danger(this.intl.t('fs.ams.rules.name_already_taken'), AR_FLASH_MSG_PROPS);
				}
				else{
					this.flashMessages.danger(failure, AR_FLASH_MSG_PROPS);
				}
			});
	}

	@action
	updateAlertRuleCondition(newVal){
		this.args.model.condition_match_criteria = newVal.value;
		this.selectedCondition = newVal;
	}

	@action
	saveRule() {
		if (this.validate()) {
			this.saveModel();
			this.showError = false;
		} else {
			this.showError = true;
			schedule('afterRender', () => {
				let dropdownSelector = '.has-error .form-field input, .has-error .form-field .ember-basic-dropdown';
				let dropdownEl = this.element.querySelector(dropdownSelector);
				dropdownEl && dropdownEl.focus();
			});
		}
	}

	@action
	openModal() {
		this.modalActive = true;
	}

	@action
	validateModal() {
		this.modalActive = false;
	}

	@action
	cancel(){
		let hasChangedAttr = Object.keys(this.args.model.changedAttributes()).length;
		if(this.enableSave && hasChangedAttr){
			this.cancelModalActive = true;
		}else {
			this.navigateToRulesList();
		}
	}

	@action
	cancelModal(){
		if (!this.args.model.isNew) {
			this.args.model.rollbackAttributes();
		}
		this.navigateToRulesList();
	}

	@action
	deleteModel() {
		this.args.model.destroyRecord()
			.then(() => this.navigateToRulesList());
	}

	@action
	onUpdateModel(fragmentName, newFragmentValue){
		let fragment = this.args.model.get(fragmentName)
		for (const fragKey in newFragmentValue) {
			fragment.set(fragKey, newFragmentValue[fragKey]);
		}
	}

	@action
	toggleDeleteModal(){
		this.deleteModalActive = true;
	}

	@action
	resetValidation(){
		this.showError = false;
	}

	willDestroy() {
		if (this.args.model.isNew) {
			this.store.unloadRecord(this.args.model);
		}
	}
}
