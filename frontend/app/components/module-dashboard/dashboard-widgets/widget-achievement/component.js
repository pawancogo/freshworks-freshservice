import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import autoImportHighchart from 'freshservice/utils/dynamic-auto-imports/highchart';

import { QUEST_BADGES_PATHS, FILTER_QUERY_PARAMS } from 'freshservice/constants/quest/quest-constants';
import { PIE_BASE_CONFIG } from 'freshservice/constants/chart-constants';
//constants
import { 
	deepCloneNestedObject,
	roundOffToK
} from 'freshservice/utils/common';

export default class WidgetAchievementComponent extends Component {
    questBadgesPath = QUEST_BADGES_PATHS;

	@tracked isHighchartsImported = false;

	constructor() {
		super(...arguments);
		// dynamic import of highcharts
		autoImportHighchart(['accessibility']).then(() => this.isHighchartsImported = true);
	}

	get chartData() {
		let plotData = [{
			data: [{
				"y": this.data.current_points
			}]
		}];

		if (this.data.next_level) {
			plotData[0].data.push({
				"y": this.data.next_level.scoreboard_level.points - this.data.current_points
			});
		}

		return plotData;
	}

	get chartConfig() {
		let chartConfig = deepCloneNestedObject(PIE_BASE_CONFIG);

		chartConfig.chart.height = 180;
		chartConfig.chart.width = 175;

		chartConfig.subtitle.text = roundOffToK(this.data.current_points);
		chartConfig.subtitle.style = { 
			color: "#555ABF", 
			fontSize: "14px", 
			fontWeight: "600",
			fontFamily: chartConfig.subtitle.style.fontFamily
		};
		
		chartConfig.title.text = "";

		chartConfig.plotOptions.pie.dataLabels.enabled = false;

		chartConfig.navigation = {
			buttonOptions: {
				enabled: false
			}
		};

		return chartConfig;
	}

	get currentWidget() {
		return this.args.widget;
	}

	get data() {
		let widget = this.currentWidget;

		return widget && widget.widgetData;
	}

	get questCount() {
		return !this.data ? 0 : this.data.quests.length;
	}

	get isNotNewAgent() {
		return !(this.data.quests && this.data.quests.length === 0 && this.data.current_level === null &&  this.data.current_points === null);
	}

	get remainingCount() {
		if (this.data.next_level && this.data.current_points) {
			return this.data.next_level.scoreboard_level.points - this.data.current_points
		} else {
			return 0;
		}
	}

	get showAllParams() {
		let obj = {filter: FILTER_QUERY_PARAMS.ALL};

		if(this.currentWidget?.configData.workspaceId) {
			obj.workspace_id = this.currentWidget.configData.workspaceId;
		}

		return obj;
	}
}
