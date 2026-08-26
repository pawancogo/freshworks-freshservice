import Component from '@glimmer/component';
import { tracked } from "@glimmer/tracking";
import { inject as service } from '@ember/service';
import EmberObject, { action } from '@ember/object';
import { DAY_PASS_AUTO_RECHARGE_DROPDOWN_FORM } from 'freshservice/constants/day-pass';

export default class AutoRechargeComponent extends Component {
  @service intl;
  @service fetch;
  @service flashMessages;

  @tracked formSchema = DAY_PASS_AUTO_RECHARGE_DROPDOWN_FORM;
  @tracked showEditCard = false;

  @tracked modelSchema = EmberObject.create({
    dayPassAutoRechargeAmount: null
  });

  constructor() {
    super(...arguments);
    this.updateDropdownChoices();
  }

  updateDropdownChoices() {
    const choices = this.args.dayPassAmountsList.map(amount => {
      return { id: amount[0], label: `${amount[0]} ${this.intl.t('fs.day_pass_management.day_passes')}` };
    });
    this.formSchema.fields[0].getChoices = choices;
    this.updateModelSchema(this.args.autoRechargeQuantity);
  }

  updateModelSchema(val) {
    this.update(this.modelSchema, 'dayPassAutoRechargeAmount', val);
  }

  async updateAutoRechargeDayPasses() {
    const url = 'admin/day-passes';
    try {
      const res = await this.fetch.request(url, {
        method: 'POST',
        body:{
          day_pass_config: {
            recharge_quantity: this.modelSchema.dayPassAutoRechargeAmount
          }
        }
      });
      if (res.day_pass_config){
        this.flashMessages.success(this.intl.t('fs.day_pass_management.auto_recharge_updated'));
        this.updateModelSchema(res.day_pass_config.recharge_quantity);
        this.toggleEditCard();
      } else {
        this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
      }
    }
    catch(e) {
      this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
      console.log(e);
    }
  }

  @action
  toggleEditCard() {
    this.showEditCard = !this.showEditCard;
  }

  @action
  save(){
    this.updateAutoRechargeDayPasses();
  }

  @action
  cancel(){
    this.updateModelSchema(this.args.autoRechargeQuantity);
    this.toggleEditCard();
  }

  @action
  update(model, property, value){
    model.set(property, value);
  }

}