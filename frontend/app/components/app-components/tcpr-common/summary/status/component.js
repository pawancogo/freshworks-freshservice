import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { MODULES_WITH_DUEBY, MODULES_WITH_EDIT_DUEBY_IN_SUMMARY } from 'freshservice/constants/app-components/summary-constants';
import { RESOLVED_STATUSES } from 'freshservice/constants/tickets/summary-constants';
import { RESOLVED_STATUSES as CHANGE_RESOLVED_STATUSES } from 'freshservice/constants/changes/summary-constants';
import { RESOLVED_STATUSES as RELEASE_RESOLVED_STATUSES } from 'freshservice/constants/releases/summary-constants';
import { PROBLEM_STATUS_ID_BY_VALUE } from 'freshservice/constants/problems/common';

import { isEntityResolvedEarlier } from 'freshservice/utils/sla-status';

export default class AppComponentsTcprCommonSummaryStatusComponent extends Component {
    @service moment;
    @service currentAccount;

    get model() {
        return this.args.model;
    }

    /* 
        This method has been overridden in MSP mode,
        Ensure any further changes are updated in the overridden component class inside the msp folder.
    */
    get showWorkspaceDetails() {
        return this.currentAccount.isMultiWorkspaceMode;
    }

    get showDueFields() {
        return MODULES_WITH_DUEBY.includes(this.args.modelType);
    }

    get statusName() {
        return this.model.summaryStatus?.name;
    }

    get isCompletedItem() {
        const RESOLVED_STATES = {
            tickets: RESOLVED_STATUSES,
            problems: [PROBLEM_STATUS_ID_BY_VALUE['CLOSED']],
            changes: CHANGE_RESOLVED_STATUSES,
            releases: RELEASE_RESOLVED_STATUSES
        };

        return RESOLVED_STATES[this.args.modelType]?.includes(this.model.currentStatus);
    }

    get canShowResolutionStatus() {
        // resolutionStatus is not shown for problems if problem sla policy is not enabled.
        if (this.args.modelType === 'problems' && !this.currentAccount.isProblemSlaPolicyEnabled) {
            return false;
        }

        return MODULES_WITH_EDIT_DUEBY_IN_SUMMARY.includes(this.args.modelType) && this.isCompletedItem && !this.args.hideDueBy;
    }

    get getResolutionStatusTag() {
        return isEntityResolvedEarlier(this.model, this.moment) ? 'on_time' : 'late'
    }
}
