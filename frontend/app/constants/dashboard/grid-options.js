const DEFAULT_WIDGET_GRID_OPTIONS = {
  width: 6,
  cellHeight: 134,
  verticalMargin: 16,
  horizontalMargin: 16,
  disableResize: true,
  staticGrid: true,
  disableDrag: true,
	animate: true,
  column: 6
};

const DEFAULT_CELL_HEIGHT = {
  cellHeight: 134
};

const CUSTOM_WIDGET_GRID_OPTIONS = {
  cellHeight: 134,
  verticalMargin: 16,
  horizontalMargin: 16,
  disableResize: true,
  animate: true,
  column: 6,
  float: false,
  placeholder_class: 'grid-stack-placeholder',
  draggable: {
    appendTo: '.dashboard-widgets-container'
  }
};

const GRID_OPTIONS_MAP = {
  'default': DEFAULT_WIDGET_GRID_OPTIONS,
  'custom': CUSTOM_WIDGET_GRID_OPTIONS
};

export { DEFAULT_WIDGET_GRID_OPTIONS, CUSTOM_WIDGET_GRID_OPTIONS, DEFAULT_CELL_HEIGHT, GRID_OPTIONS_MAP };
