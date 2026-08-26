import Component from '@glimmer/component';
import { tracked } from "@glimmer/tracking";
import EmberObject, { action, set } from '@ember/object';
import { inject as service } from '@ember/service';
import { DAY_PASS_DROPDOWN_FORM } from 'freshservice/constants/day-pass';

export default class DayPassDetailsComponent extends Component {
  @service fetch;
  @service intl;
  @service currentAccount;
  @service flashMessages;

  @tracked dayPassConfigs = {};
  @tracked dayPassAmountsList = [];

	@tracked dayPassPurchaseAmount = 0;
	@tracked showBuyNowModal = false;
	@tracked formSchema = DAY_PASS_DROPDOWN_FORM;
	@tracked modelSchema = EmberObject.create({
		dayPassAmount: null
	});

	isSuspendedAccount = this.currentAccount.isSuspended();

	get canShowBuyDayPass() {
		return this.currentAccount.isActive();
	}

 get canBuyDayPass() {
		return this.canShowBuyDayPass && this.currentAccount.subscription.has_credit_card && !this.currentAccount.subscription.not_editable_plan;
 }

	get autoRechargeToggleValue() {
		return this.canBuyDayPass && this.dayPassConfigs.auto_recharge;
	}

	constructor() {
		super(...arguments);
		this.loadDayPassConfigs();
	}

  async loadDayPassConfigs() {
    const url = 'admin/day-passes';
    try {
      const res = await this.fetch.request(url, { method: 'GET' });
      if(res) {
							this.dayPassConfigs = res.day_pass_config;
							this.dayPassAmountsList = res.day_pass_amounts;
							this.updateDropdownChoices();
						} else {
							this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
						}
    }
    catch(e) {
      this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
      console.log(e);
    }
  }

	async buyDaypasses() {
		const url = 'admin/day-passes/buy-now ';
		try {
			const res = await this.fetch.request(url, {
				method: 'PUT',
				body:{
					quantity: this.modelSchema.dayPassAmount
				}
			});
			this.dayPassConfigs = res?.day_pass_config;
			this.flashMessages.success(this.intl.t('fs.day_pass_management.buy_day_pass_success_msg', { quantity: this.modelSchema.dayPassAmount }));
		}
		catch(e) {
			this.flashMessages.danger(this.intl.t('fs.day_pass_management.buy_day_pass_failure_msg'));
			console.log(e);
		}
	}

  async toggleDayPassAutoRecharge() {
    const url = 'admin/day-passes/toggle-auto-recharge';
    try {
      const res = await this.fetch.request(url, { method: 'PUT' });
      if (res.day_pass_config){
        this.dayPassConfigs = res.day_pass_config;
        this.flashMessages.success(this.intl.t(`fs.day_pass_management.auto_recharge_${this.dayPassConfigs.auto_recharge ? 'enabled' : 'disabled'}`));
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
	updateDropdownChoices() {
		const choices = this.dayPassAmountsList.map(amount => {
			return {
				id: amount[0],
				amount: amount[1],
				label: this.intl.t('fs.day_pass_management.day_pass_pack',  { quantity: amount[0], amount: amount[1], currency: this.currentAccount.subscription.currency_symbol })
			}
		});
		set(this.formSchema.fields[0], 'editable', this.canBuyDayPass);
		set(this.formSchema.fields[0], 'getChoices', choices);
		this.update(this.modelSchema, 'dayPassAmount', choices[0].id);
	}

	@action
	onBuyNow() {
		this.dayPassPurchaseAmount = this.formSchema.fields[0].getChoices.find(dayPass => dayPass.id == this.modelSchema.dayPassAmount)?.amount;
		this.showBuyNowModal = true;
	}

	@action
	confirmAction() {
		this.showBuyNowModal = false;
		this.buyDaypasses();
	}

  @action
  update(model, property, value){
    model.set(property, value);
  }

  @action
  onToggleDayPassAutoRecharge() {
    this.toggleDayPassAutoRecharge();
  }
}
