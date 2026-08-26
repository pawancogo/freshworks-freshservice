/**
 * Generic Ellipsis Tooltip Plugin
 * 
 * Automatically adds tooltips to elements when their content is truncated with ellipsis.
 * Supports multiple containers, custom target elements, and configurable tooltip options.
 * 
 * USAGE EXAMPLES:
 * 
 * 1. Basic usage (uses defaults for breadcrumb containers):
 *    initializeEllipsisTooltips();
 * 
 * 2. Custom containers:
 *    initializeEllipsisTooltips({
 *      containers: ['.my-container', '.another-container']
 *    });
 * 
 * 3. Custom target elements:
 *    initializeEllipsisTooltips({
 *      containers: ['.table-container'],
 *      targetElements: ['.table-cell', '.truncated-text']
 *    });
 * 
 * 4. Custom tooltip options:
 *    initializeEllipsisTooltips({
 *      containers: ['.card-container'],
 *      targetElements: ['.card-title'],
 *      tooltipOptions: {
 *        placement: 'top',
 *        delay: [500, 100],
 *        theme: 'dark'
 *      }
 *    });
 * 
 * 5. With attribute observation (watches for class/title changes):
 *    initializeEllipsisTooltips({
 *      containers: ['.dynamic-content'],
 *      observeAttributes: true
 *    });
 * 
 * 6. Add tooltip to specific elements manually:
 *    addEllipsisTooltip('.my-truncated-elements');
 * 
 * HTML USAGE:
 * 
 * 1. Add class 'ellipsis-target' to any element:
 *    <div class="ellipsis-target">Very long content that might be truncated...</div>
 * 
 * 2. Use data attribute for custom tooltip text:
 *    <span class="ellipsis-target" data-ellipsis-tooltip="Custom tooltip text">Truncated</span>
 * 
 * 3. Use data-ellipsis-tooltip attribute directly:
 *    <p data-ellipsis-tooltip="Full content here">Short...</p>
 * 
 * BACKWARD COMPATIBILITY:
 * - Old string-based container selector still works
 * - All existing breadcrumb-related functionality preserved
 */
(function ($) {
	/**
	 * Configuration object for default selectors
	 */
	var DEFAULT_CONFIG = {
		containers: [
			'.breadcrumb-container',
			'.header-opt-menu', 
			'.email_notification_header',
			'.breadcrumbs_header'
		],
		targetElements: [
			'.breadcrumb-item',
			'.ellipsis-target',
			'[data-ellipsis-tooltip]'
		],
		observeAttributes: false,
		tooltipOptions: {
			placement: 'bottom',
			delay: [200, 0],
			arrow: true
		}
	};

	/**
	 * Generic ellipsis tooltip initializer
	 * @param {Object|string} options - Configuration object or container selector string (for backward compatibility)
	 */
	function initializeEllipsisTooltips(options) {
		options = options || {};
		
		// Handle backward compatibility - if options is a string, treat it as containerSelector
		if (typeof options === 'string') {
			options = { containers: options.split(',').map(function(s) { return s.trim(); }) };
		}
		
		// Merge with defaults
		var config = {
			containers: options.containers || DEFAULT_CONFIG.containers,
			targetElements: options.targetElements || DEFAULT_CONFIG.targetElements,
			observeAttributes: options.observeAttributes || DEFAULT_CONFIG.observeAttributes,
			tooltipOptions: Object.assign({}, DEFAULT_CONFIG.tooltipOptions, options.tooltipOptions || {})
		};
		
		// Ensure containers is an array
		var containers = Array.isArray(config.containers) ? config.containers : [config.containers];
		
		containers.forEach(function(container) {
			var containerElement = document.querySelector(container);
			if (!containerElement) return;
			
			// Initialize existing elements
			initializeElementsInContainer(containerElement, config);
			
			// Watch for DOM changes (elements added/removed)
			var mutationObserver = new MutationObserver(function(mutations) {
				var shouldReinitialize = false;
				mutations.forEach(function(mutation) {
					if (mutation.type === 'childList') {
						// Check if target elements were added or removed
						mutation.addedNodes.forEach(function(node) {
							if (node.nodeType === Node.ELEMENT_NODE && 
								(hasTargetElement(node, config.targetElements) || 
								 node.querySelector(config.targetElements.join(',')))) {
								shouldReinitialize = true;
							}
						});
					}
					
					// Optionally observe attribute changes
					if (config.observeAttributes && mutation.type === 'attributes') {
						var target = mutation.target;
						if (isTargetElement(target, config.targetElements)) {
							shouldReinitialize = true;
						}
					}
				});
				
				if (shouldReinitialize) {
					setTimeout(function() { initializeElementsInContainer(containerElement, config); }, 50);
				}
			});
			
			var observerConfig = {
				childList: true,
				subtree: true
			};
			
			if (config.observeAttributes) {
				observerConfig.attributes = true;
				observerConfig.attributeFilter = ['class', 'title', 'data-ellipsis-tooltip'];
			}
			
			mutationObserver.observe(containerElement, observerConfig);
		});
	}
	
	/**
	 * Check if an element matches any of the target selectors
	 */
	function isTargetElement(element, targetSelectors) {
		return targetSelectors.some(function(selector) {
			try {
				return element.matches(selector);
			} catch (e) {
				return false;
			}
		});
	}
	
	/**
	 * Check if an element has any target elements (including itself)
	 */
	function hasTargetElement(element, targetSelectors) {
		return isTargetElement(element, targetSelectors);
	}
	
	/**
	 * Initialize tooltip-eligible elements within a container
	 */
	function initializeElementsInContainer(container, config) {
		var elements = container.querySelectorAll(config.targetElements.join(','));

		elements.forEach(function(el) {
			var target = el.firstElementChild || el;
			if (!target) return;

			// Remove existing observers to avoid duplicates
			if (target._resizeObserver) {
				target._resizeObserver.disconnect();
			}

			var resizeObserver = new ResizeObserver(function() {
				applyTooltipIfEllipsed(target, config.tooltipOptions);
			});

			target._resizeObserver = resizeObserver;
			resizeObserver.observe(target);
			applyTooltipIfEllipsed(target, config.tooltipOptions);
		});
	}

	/**
	 * Applies a tooltip to the given element if its content is ellipsed (i.e., overflowing).
	 * If the element's text overflows its visible area, a tooltip is added using Tippy.js.
	 * Otherwise, any existing tooltip is removed.
	 *
	 * @param {HTMLElement} element - The DOM element to check for ellipsis and apply/remove tooltip.
	 * @param {Object} tooltipOptions - Configuration options for the tooltip
	 */
	function applyTooltipIfEllipsed(element, tooltipOptions) {
		tooltipOptions = tooltipOptions || DEFAULT_CONFIG.tooltipOptions;
		var isOverflowing = element.offsetWidth < element.scrollWidth;

		if (element._tippy) {
			element._tippy.destroy();
		}

		if (isOverflowing) {
			// Get tooltip text from data attribute, title, or text content
			var tooltipText = element.getAttribute('data-ellipsis-tooltip') || 
							 element.getAttribute('title') ||
							 element.textContent.trim();

			if (tooltipText) {
				tippy(element, Object.assign({
					content: tooltipText
				}, tooltipOptions));
			}
		} else {
			element.removeAttribute("title");
		}
	}

	// Export functions to global scope
	window.initializeEllipsisTooltips = initializeEllipsisTooltips;
	window.applyTooltipIfEllipsed = applyTooltipIfEllipsed;
	
	// Utility function for manual reinitialization (backward compatibility)
	window.reinitializeBreadcrumbTooltips = function(containerSelector) {
		initializeEllipsisTooltips(containerSelector || {
			containers: ['.header-opt-menu', '.breadcrumb-container', '.email_notification_header', '.breadcrumbs_header']
		});
	};
	
	// Utility function for adding ellipsis tooltips to any element
	window.addEllipsisTooltip = function(selector, options) {
		options = options || {};
		var elements = document.querySelectorAll(selector);
		elements.forEach(function(el) {
			applyTooltipIfEllipsed(el, Object.assign({}, DEFAULT_CONFIG.tooltipOptions, options));
		});
	};
})(jQuery);
