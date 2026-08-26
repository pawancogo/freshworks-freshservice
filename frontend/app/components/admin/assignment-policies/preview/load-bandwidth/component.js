import Component from '@glimmer/component';
import { COLORS } from 'freshservice/constants/common/colors';

const PERCENT_LEGEND_PLACEMENT_RIGHT = 'right';
const HUNDRED = 100;

export default class AdminAssignmentPoliciesPreviewLoadBandwidthComponent extends Component {

    get agent() {
        return this.args.agent;
    }

    get loadBandwidthData() {
        return {
            total: this.agent.limit,
            progress: this.agent.available_bandwidth
        }
    }

    get progressBarOptions() {
        return {
            strokeWidth: 4,
	        animation: false,
	        backgroundColor: COLORS.SEMANTIC_SUCCESS_MILDEST,
	        progressColour: COLORS.SEMANTIC_SUCCESS,
	        overflowColour: COLORS.SEMANTIC_SUCCESS,
        }
    }

    get legendPlacement() {
        return this.args.percentLegendPlacement || PERCENT_LEGEND_PLACEMENT_RIGHT;
    }

    get bandwidthInPercent() {
        let percent = 0;
        if(this.agent.limit > 0) {
            percent = Math.floor((this.agent.available_bandwidth * HUNDRED) / this.agent.limit)
        }
        return `${percent}%`;
    }
}
