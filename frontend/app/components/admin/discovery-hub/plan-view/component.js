import Component from '@glimmer/component';
import { PLAN_BADGE, PLAN_FEATURES, PLAN_TYPE, DISC_CUSTOMER_TYPES } from 'freshservice/constants/admin/discovery-hub';
import { inject as service } from '@ember/service';

export default class AdminDiscoveryHubPlanViewComponent extends Component {
    @service intl;
    @service currentAccount;
    get features() {
        return PLAN_FEATURES[this.args.planType];
    }

    get isPlanTypeBasic() {
        return this.args.planType === PLAN_TYPE.BASIC;
    }

    get planIcon() {
        return this.isPlanTypeBasic ? 'single-block' : 'multi-block';
    }

    get planBadge() {
        const planBadge = this.isPlanTypeBasic ? PLAN_BADGE.BASIC : (this.isExistingAdvancedUser ? PLAN_BADGE.ADVANCED_CURRENT : PLAN_BADGE.ADVANCED);
        return [{
            ...planBadge,
            visibility: this.isPlanTypeBasic ? this.args.isCurrentPlan : true,
        }]
    }

    get isITAMNewUser() {
        return this.args.userType === DISC_CUSTOMER_TYPES.ITAM_NEW_USER;
    }
    
    get isExistingBasicUser() {
        return this.args.userType === DISC_CUSTOMER_TYPES.EXIS_BASIC_USER;
    }

    get isExistingAdvancedUser() {
        return this.args.userType === DISC_CUSTOMER_TYPES.EXIS_ADVAN_USER;
    }

    get isHybridUser() {
        return this.currentAccount.hasTempFeature('itam_hybrid_discovery');
    }
}
