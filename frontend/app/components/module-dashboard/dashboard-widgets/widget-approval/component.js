import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { THRESHOLD_CLASS_DATA } from 'freshservice/constants/dashboard/widget-library';
import translatePaths from 'freshservice/utils/translate-path-value';

export default class WidgetApprovalComponent extends Component {
    
    @service intl;

    constructor() {
		super(...arguments);

		translatePaths(THRESHOLD_CLASS_DATA, this.intl);
    }
    
    get currentWidget() { 
        return this.args.widget; 
    }

    get thresholdIcon() {
        return THRESHOLD_CLASS_DATA['alert-card']
    }
}
