import { Factory, trait } from 'ember-cli-mirage';
import { WIDGET_TYPES, MODULE_TYPES } from 'freshservice/constants/dashboard/widget-library';

// ConfigData constants for each widget type
const SCORECARD_CONFIG_DATA = {
	$type: 'scorecard',
	filterId: null,
	subFilterId: null,
	label: '',
	color: 'white',
	thresholdAlert: null,
	thresholdMin: null
};

const BARCHART_CONFIG_DATA = {
	$type: 'barchart',
	filterId: null,
	category: null,
	label: ''
};

const PIECHART_CONFIG_DATA = {
	$type: 'piechart',
	filterId: null,
	category: null,
	label: ''
};

// Mapping widget types to their configData constants
const WIDGET_CONFIG_DATA_MAP = {
	[WIDGET_TYPES.scoreCard]: SCORECARD_CONFIG_DATA,
	[WIDGET_TYPES.barChart]: BARCHART_CONFIG_DATA,
	[WIDGET_TYPES.donutChart]: PIECHART_CONFIG_DATA
};

export default Factory.extend({
	id(i) {
		return i + 1;
	},
	type() {
		return WIDGET_TYPES.scoreCard;
	},
	name() {
		return '';
	},
	moduleType() {
		return MODULE_TYPES.tickets; // '1' for Tickets module
	},
	width() {
		return 1;
	},
	height() {
		return 1;
	},
	x() {
		return 0;
	},
	y() {
		return 0;
	},
	active() {
		return true;
	},
	configData() {
		return WIDGET_CONFIG_DATA_MAP[this.type];
	},

	asScorecard: trait({
		type() {
			return WIDGET_TYPES.scoreCard;
		},
		width() {
			return 1;
		},
		height() {
			return 1;
		},
		configData() {
			return SCORECARD_CONFIG_DATA;
		}
	}),

	asBarchart: trait({
		type() {
			return WIDGET_TYPES.barChart;
		},
		width() {
			return 2;
		},
		height() {
			return 3;
		},
		configData() {
			return BARCHART_CONFIG_DATA;
		}
	}),

	asPiechart: trait({
		type() {
			return WIDGET_TYPES.donutChart;
		},
		width() {
			return 2;
		},
		height() {
			return 3;
		},
		configData() {
			return PIECHART_CONFIG_DATA;
		}
	}),

	forJourneys: trait({
		moduleType() {
			return MODULE_TYPES.journeys;
		}
	}),
});
