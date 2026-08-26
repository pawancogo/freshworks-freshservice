var DEFAULT_TOOLTIP_CONFIG = {
	tooltipTop: -28
};

var FsTooltip = function(config) {
	if(!(this instanceof FsTooltip))
    return new FsTooltip(config);

	this.config = Object.assign({}, DEFAULT_TOOLTIP_CONFIG, config);
	this.init();
};

FsTooltip.prototype = {
	init: function() {
		if ( !this.config.appendTo ) {
			this.createTooltip();
		}
		
		// skipDefaultEvent: option to skip, the defaultEvents attachment
		// useful when we want to show/hide the tooltip manually
		if(!this.config.skipDefaultEvent) {
			this.attachEvents();
		}
	},

	createTooltip: function() {
		var tooltipHtml = '<div class="fs-overflow-tooltip">' + this.config.tooltipText + '</div>';
		if ( this.config.appendTo ) {
			this.tooltip = $(tooltipHtml);
			$(this.config.appendTo).append(this.tooltip);
		} else {
			this.tooltip = $(tooltipHtml).insertAfter(this.config.targetParent);
		}
	},

	attachEvents: function() {
		$(this.config.targetParent).on('mouseenter', this.config.targetSelector, this.showTooltip.bind(this));
		$(this.config.targetParent).on('mouseleave', this.config.targetSelector, this.hideTooltip.bind(this));
	},

	showTooltip: function(e) {
		var target = e.currentTarget;
		
		var top = target.offsetTop - this.config.targetParent.scrollTop + this.config.tooltipTop;
		var left = this.config.offsetLeft ? target.offsetLeft + this.config.offsetLeft : target.offsetLeft;

		if ( this.config.appendTo ) { // Fixed positioning
			var rect = target.getBoundingClientRect();
			top = rect.top + document.documentElement.scrollTop + this.config.tooltipTop;
			left = rect.left;
			this.createTooltip();
		}

		this.tooltip.show();
		this.tooltip.css({
			top: top + 'px',
			left: left + 'px'
		});
	},

	hideTooltip: function() {
		if ( this.config.appendTo ) {
			this.tooltip.remove();
		} else {
			this.tooltip.hide();
		}
	}
};
