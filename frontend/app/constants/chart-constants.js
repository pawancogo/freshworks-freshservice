/*
    This is the base configuration for a pie chart
    title text, subtitle text and the chart section
    colours should be assigned before passing to highcharts
*/

const FONT_FAMILY = '-apple-system, BlinkMacSystemFont, "Segoe UI", "Roboto", "Helvetica Neue", Arial, sans-serif !default';
const FONT_COLOR = 'var(--color-text-primary)';
const FONT_SIZE_12 = '12px';
const FONT_SIZE_14 = '14px';
const TOOLTIP_BACKGROUND_COLOR = 'var(--color-fill-surface)';
const BORDER_RADIUS = 4;
const FONT_WEIGHT_BOLD = '500';
const LEGEND_MARGIN = 6;
const CHART_BG = 'var(--color-fill-surface)';

const TCPR_MODULES = ['tickets', 'changes', 'problems', 'releases'];
const TASKS_MODULE = 'tasks';
const JOURNEY_MODULES = ['onboardings', 'offboardings', 'journeys'];
const REACT_AUTOCOMPLETE_FIELDS = ['assignee_id'];

const CHART_COLORS = [
	'var(--color-chart-category-13)',
	'var(--color-chart-category-11)',
	'var(--color-chart-category-16)',
	'var(--color-chart-category-04)',
	'var(--color-chart-category-01)',
	'var(--color-chart-category-20)',
	'var(--color-chart-category-14)',
	'var(--color-chart-category-15)',
	'var(--color-chart-category-10)',
	'var(--color-chart-category-19)',
	'var(--color-chart-category-06)',
	'var(--color-chart-category-09)',
	'var(--color-chart-category-11)',
	'var(--color-chart-category-17)'
];

const GRADIENT_COLOR_PALETTE = CHART_COLORS.map(color => [color, color]);

// TODO [CLEANUP_CLASSIC_UI]: Remove the below constant once classic ui is sunset
const CLASSIC_GRADIENT_COLOR_PALETTE = [
	['#97ABFF', '#123597'],
	['#FFE985', '#FA742B'],
	['#43CBFF', '#9708CC'],
	['#FDEB71', '#F8D800'],
	['#ABDCFF', '#0396FF'],
	['#FEB692', '#EA5455'],
	['#79F1A4', '#0E5CAD'],
	['#F97794', '#623AA2'],
	['#F0FF00', '#58CFFB'],
	['#FFF5C3', '#9452A5'],
	['#90F7EC', '#32CCBC'],
	['#8D9FAF', '#586C7E'],
	['#F05F57', '#360940'],
	['#D5DEE7', '#A5B2BD']
];

let _modernGradientPalette = null;
// TODO [CLEANUP_CLASSIC_UI]: Remove the below constant once classic ui is sunset
let _classicGradientPalette = null;

const createGradientPalette = (colorPalette) => {
	return colorPalette.map((colorPair) => ({
		linearGradient: { x1: 0, y1: 1, x2: 1, y2: 0 },
		stops: [[0, colorPair[0]], [1, colorPair[1]]]
	}));
};

/* istanbul ignore next */
const getHighchartGradientPalette = (isModern) => {
	
	if (isModern) {
		if (!_modernGradientPalette) {
			_modernGradientPalette = createGradientPalette(GRADIENT_COLOR_PALETTE);
		}
		return _modernGradientPalette;
	} else {
		// TODO [CLEANUP_CLASSIC_UI]: Remove the else block once classic ui is sunset
		if (!_classicGradientPalette) {
			_classicGradientPalette = createGradientPalette(CLASSIC_GRADIENT_COLOR_PALETTE);
		}
		return _classicGradientPalette;
	}
};

/* istanbul ignore next */
const getChartColors = (isModern) => {
	return isModern ? CHART_COLORS : CLASSIC_GRADIENT_COLOR_PALETTE.map(pair => pair[0]); // TODO [CLEANUP_CLASSIC_UI]: Remove flag once classic ui is sunset
};

const GRADIENT_DISABLED = [{
	linearGradient: {},
	stops: [
		[0, "var(--color-fill-base)"],
		[1, "var(--color-fill-base)"]
	]
}];

const PIE_BASE_CONFIG = {
	chart: {
		type: 'pie',
		backgroundColor: CHART_BG
	},
	title: {
		verticalAlign: 'middle',
		y: -3,
		style: {
			fontSize: "14px",
			fontFamily: FONT_FAMILY,
			fontWeight: 'bold'
		}
	},
	subtitle: {
		verticalAlign: 'middle',
		style: {
			fontSize: "12px",
			fontFamily: FONT_FAMILY,
			color: 'var(--color-text-secondary)'
		}
	},
	tooltip: {
		useHTML: true,
		pointFormat: '<b>{point.percentage:.0f}%<b>',
		style: {
			fontSize: 10,
			fontFamily: FONT_FAMILY
		}
	},
	plotOptions: {
		pie: {
			borderColor: 'var(--color-boundary-border-inverse)',
			innerSize: '65%',
			size: '70%',
			animation: false,
			dataLabels: {
				enabled: true,
				useHTML: true,
				distance: 20,
				format: '{point.name}<br>({point.y})',
				style: {
					fontSize: 12,
					fontFamily: FONT_FAMILY,
					color: 'var(--color-text-secondary)',
					fontWeight: 'normal'
				}
			},
			states: {
				hover: {
					halo: {
						size: 0
					}
				},
				inactive: {
					opacity: 1
				}
			}
		}
	}
}

const PIE_DISABLED_CONFIG =  {
	chart: {
		type: 'pie',
		backgroundColor: 'var(--color-fill-surface)'
	},
	title: {
        text: '-',
		verticalAlign: 'middle',
		y: -3,
		style: {
			fontSize: 14,
			fontWeight: 'bold',
			fontFamily: FONT_FAMILY
		}
	},
	subtitle: {
		verticalAlign: 'middle',
		style: {
			fontSize: 12,
			color: 'var(--color-text-secondary)',
			fontFamily: FONT_FAMILY
		}
	},
	tooltip: {
		enabled: false,
	},
	plotOptions: {
		pie: {
			borderColor: 'var(--color-boundary-border-inverse)',
			innerSize: '65%',
            size: '70%',
			animation: false,
            colors: GRADIENT_DISABLED,
			dataLabels: {
				enabled: false
            },
            enableMouseTracking: false
		}
    },
    series: [{
        data: [
            { name: '', y: 1}
        ]
    }]
}

export {
	TCPR_MODULES,
	TASKS_MODULE,
	JOURNEY_MODULES,
	REACT_AUTOCOMPLETE_FIELDS,
	PIE_BASE_CONFIG,
	PIE_DISABLED_CONFIG,
	CLASSIC_GRADIENT_COLOR_PALETTE, // TODO [CLEANUP_CLASSIC_UI]: Remove the constant once classic ui is sunset
	GRADIENT_COLOR_PALETTE,
	CHART_COLORS,
	getHighchartGradientPalette,
	getChartColors,
	FONT_FAMILY,
	FONT_COLOR,
	FONT_SIZE_12,
	FONT_SIZE_14,
	FONT_WEIGHT_BOLD,
	BORDER_RADIUS,
	LEGEND_MARGIN,
	TOOLTIP_BACKGROUND_COLOR,
	CHART_BG
}
