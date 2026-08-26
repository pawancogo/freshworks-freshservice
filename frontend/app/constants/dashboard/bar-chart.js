const CHART_CONFIG = {
  credits: false,
  tooltip: {
    enabled: false
  },
  chart: {
    animation: true,
    backgroundColor: null,
    spacingBottom: 0,
    spacingRight: 50,
    margin: 0,
    style: {
      fontFamily: '-apple-system, BlinkMacSystemFont, "Segoe UI", "Roboto", "Helvetica Neue", Arial, sans-serif !default'
    }
  },
  title: {
    text: '',
    style: {
      display: 'none'
    }
  },
  xAxis: [{
    gridLineWidth: 0,
    tickLength: 0,
    lineWidth: 0,
    categories: [],
    labels: {
      x: 0,
      y: -13,
      align: 'left',
      staggerLines: 1,
      style: {
        fontSize: '13px',
        width: '380px',
        overflow: 'hidden',
        'text-overflow': 'ellipsis',
        color: 'var(--color-text-primary)'
      },
      useHTML: true
    }
  }],
  yAxis: {
    min: 0,
    max: 5,
    endOnTick: false,
    tickInterval: 1,
    gridLineWidth: 0,
    tickLength: 0,
    lineWidth: 0,
    title: null,
    labels: {
      enabled: false
    }
  },
  plotOptions: {
    series: {
      groupPadding: 0.5,
      cursor: 'pointer',
      states: {
        hover: {
          enabled: false
        },
        inactive: {
          enabled: false
        }
      }
    },
    bar: {
      borderWidth: 0,
      pointWidth: 12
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
    type: 'bar',
    legendIndex: 2,
    color: 'var(--color-text-semantic-info)',
    borderRadius: 8,
    threshold: 0.002,
    accessibility: {
      enabled: true,
      keyboardNavigation: {
        enabled: true
      }
    },
    states: {
      hover: {
        enabled: false
      }
    },
    events: {},
    zIndex: 10,
    className: 'pattern-series'
  },
  {
    type: 'bar',
    legendIndex: 1,
    color: 'var(--color-fill-base)',
    cursor: 'default',
    includeInDataExport: false,
    includeInCSVExport: false,
    accessibility: {
      enabled: false,
      keyboardNavigation: {
        enabled: false
      }
    },
    threshold: 0.002,
    states: {
      hover: {
        enabled: false
      }
    },
    animation: false,
    borderRadius: 8,
    dataLabels: {
      enabled: true,
      align: 'right',
      y: -18,
      x: 0,
      crop: false,
      overflow: 'none',
      format: '{point.label}',
      style: {
        fontSize: '13px',
        textOutline: false,
        fontWeight: '500',
        color: 'var(--color-text-secondary)'
      }
    }
  }
];

const GRADIENT_COLOR = {
  linearGradient: {
    x1: 0,
    x2: 0,
    y1: 0,
    y2: 1,
    gradientTransform: 'rotate(-35)'
  },
  stops: [
    [0, 'var(--color-chart-category-15)'],
    [1, 'var(--color-chart-category-15)']
  ]
};

// TODO [CLEANUP_CLASSIC_UI]: Remove the below constant once classic ui is sunset
const CLASSIC_GRADIENT_COLOR = {
  linearGradient: {
    x1: 0,
    x2: 0,
    y1: 0,
    y2: 1,
    gradientTransform: 'rotate(-35)'
  },
  stops: [
    [0, '#623AA2'],
    [1, '#F97794']
  ]
};

const getGradientColor = (isModernPage) => {
  return isModernPage ? GRADIENT_COLOR : CLASSIC_GRADIENT_COLOR; // TODO [CLEANUP_CLASSIC_UI]: Remove the flag once classic ui is sunset
};

export {
  CHART_CONFIG,
  CHART_SERIES,
  GRADIENT_COLOR, // TODO [CLEANUP_CLASSIC_UI]: Remove the constant once classic ui is sunset
  CLASSIC_GRADIENT_COLOR,
  getGradientColor
};
