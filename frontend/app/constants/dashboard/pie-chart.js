import {
	FONT_FAMILY,
	FONT_COLOR,
	FONT_SIZE_12,
	FONT_SIZE_14,
	FONT_WEIGHT_BOLD,
	TOOLTIP_BACKGROUND_COLOR,
	BORDER_RADIUS,
	LEGEND_MARGIN,
	CHART_BG
} from 'freshservice/constants/chart-constants';

const CHART_CONFIG = {
  credits: false,
  chart: {
		type: 'pie',
		backgroundColor: CHART_BG,
		plotBackgroundColor: null,
		plotBorderWidth: 0,
		plotShadow: false,
    animation: true,
		height: 280,
    style: {
      fontFamily: FONT_FAMILY
    },
		events: {},
  },
  title: {
		margin: 0,
		useHTML: true,
		y: 15,
		x: 0,
		align: 'center',
		verticalAlign: 'middle',
		floating: true,
    style: {
      fontSize: FONT_SIZE_14,
			fontFamily: FONT_FAMILY,
			fontWeight: FONT_WEIGHT_BOLD,
			color: FONT_COLOR
    }
  },
	tooltip: {
		backgroundColor: TOOLTIP_BACKGROUND_COLOR,
		borderRadius: BORDER_RADIUS,
		color: FONT_COLOR,
		useHTML: true,
		headerFormat: '<span>{point.key}</span> - {point.y}<br/>',
		pointFormat: '<strong class="widget-pie-tooltip-point widget-pie-count">{point.percentage:.1f}%</strong>',
		shadow: false,
		style: {
			fontSize: FONT_SIZE_12,
			fontFamily: FONT_FAMILY,
			color: FONT_COLOR
		},
		outside: true
	},
  plotOptions: {
    series: {
      groupPadding: 0.5,
      cursor: 'pointer'
    },
    pie: {
			borderColor: 'var(--color-boundary-border-inverse)',
			animation: false,
			dataLabels: {
				enabled: true,
				useHTML: true,
				distance: 20,
				style: {
					fontSize: FONT_SIZE_14,
					fontFamily: FONT_FAMILY,
					color: FONT_COLOR,
					fontWeight: 400,
					'text-overflow': 'ellipsis'
				}
			},
			startAngle: 0,
			cursor: 'pointer',
			endAngle: 360,
			center: ['50%', '50%'],
			size: '70%',
			borderWidth: 1,
			states: {
				inactive: {
					opacity: 1
				}
			},
			point: {
				events: {}
			}
		}
  },
  legend: {
    enabled: false
  },
  navigation: {
    buttonOptions: {
      enabled: false
    }
  }
}

const CHART_SERIES = [{
		type: 'pie',
		backgroundColor: CHART_BG,
    borderRadius: BORDER_RADIUS,
		innerSize: '60%',
    accessibility: {
      enabled: true,
      keyboardNavigation: {
        enabled: true
      }
    },
    events: {},
    className: 'pattern-series'
  }
];

const RTL = document.documentElement.getAttribute('dir') === 'rtl';

const FULL_CHART_RENDER_CONFIG = {
	chart: {
		height: '100%'
	},
	title: {
		style: {
			fontSize: "30px",
			fontWeight: FONT_WEIGHT_BOLD
		},
	},
	tooltip: {
		outside: false
	},
	plotOptions: {
		pie: {
			borderColor: 'var(--color-boundary-border-inverse)',
			showInLegend: true,
			dataLabels: false,
		},
	},
	legend: {
		enabled: true,
		layout: "vertical",
		align: 'center',
		verticalAlign: "bottom",
		rtl: RTL,
		floating: false,
		maxHeight: 200,
		itemMarginTop: LEGEND_MARGIN,
		itemMarginBottom: LEGEND_MARGIN,
		itemWidth: 200,
		labelFormat: RTL ? "<strong>{y}</strong> - {name}" : "{name} - <strong>{y}</strong>",
		itemStyle: {
			fontWeight: "normal",
			color: FONT_COLOR,
			fontSize: FONT_SIZE_14
		},
	},
};

export {
  CHART_CONFIG,
  CHART_SERIES,
	FULL_CHART_RENDER_CONFIG
};
