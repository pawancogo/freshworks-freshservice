import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action, set } from '@ember/object';
import { isArray } from '@ember/array';
import { isPresent } from '@ember/utils';
import { alias } from 'macro-decorators';
import { ALERT_ASSOCIATION_BUTTON_CONFIG } from 'freshservice/constants/ams/common';

export default class ModuleAmsAssociatedIncidentComponent extends Component {

  @service currentAccount;
  @service modal;
  @service('alerts') alertService;

  @alias('modal.showAssociationModal') showAssociationModal;

  get isTicketAssociated() {
    return !this.args.canShowIncidentAssociation
  }

  get associationBtnLabel() {
		if (this.args.addAssociateBtnLabel) {
			return this.args.addAssociateBtnLabel;
		}
    return this.alertService.isMIMImpactsEnabled ? 'fs.ams.bulk_actions.associate_ticket' : 'fs.ams.bulk_actions.associate_incident';
  }

	get canShowDisabledTooltip(){
		return isArray(this.args.model);
	}

  get associationButtonConfig() {
    if (this.alertService.isMIMImpactsEnabled) {
      return ALERT_ASSOCIATION_BUTTON_CONFIG;
    }
    return ALERT_ASSOCIATION_BUTTON_CONFIG.filter(config => config.type === 'incident');
  }

  /**
   * A function that opens the Associate Ticket Modal.
   *
   * @param {type} type - The type of the ticket
   */
  @action
  openAssociateTicketModal(type) {
    if (isPresent(this.args.model)) {
      this.showAssociationModal = true;
      /**
       *  it checks if this.args.model is an array.
       *  If it is an array, it checks if the first object in the array has a property called incidentType.
       *  If it does, it uses the set function to set the value of incidentType to the type parameter.
       *  If the first object does not have an incidentType property, it directly assigns the type parameter to it.
       *  Reason why this approach : If we try to iterate and modify the array using forEach, it will reset the original array.
       *  And also, we no need to add incidentType to every object in array which is not required it is not necessary to check all elements
       *
       *  TODO : we should find a proper way to handle below change
       */
      if (isArray(this.args.model)) {
        let selectedData = this.args.model;
        selectedData.firstObject.set('incidentType', type);
        if(!this.args.model.length){
          this.args.model.pushObjects(selectedData);
        }
      } else {
        set(this.args.model, 'incidentType', type);
      }
    }
  }

}
