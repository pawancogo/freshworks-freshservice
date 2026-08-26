/**
 * modern-tooltips.js
 * A flexible tooltip implementation using Tippy.js and Popper
 * 
 * This implementation provides:
 * - Automatic placement based on available space
 * - Arrow positioning that adapts to placement
 * - Rich content support
 * - Animation options
 * - Accessibility features
 * - Better performance
 */

(function($) {
  "use strict";

  // Store initialization flag
  var tooltipsInitialized = false;

  // Default configuration
  const defaultConfig = {
    placement: 'auto', // 'auto', 'auto-start', 'auto-end', 'top', 'bottom', 'left', 'right'
    arrow: true,
    animation: 'fade',
    delay: [100, 0], // [show delay, hide delay]
    duration: [300, 250], // [show duration, hide duration]
    interactive: false,
    allowHTML: true,
    appendTo: () => document.body,
    zIndex: 200000, // High z-index to ensure visibility
    theme: 'light',
    offset: [0, 8],
    // Prevent tooltips from going outside viewport
    popperOptions: {
      modifiers: [
        {
          name: 'preventOverflow',
          options: {
            boundary: 'viewport',
            padding: 8
          }
        },
        {
          name: 'computeStyles',
          options: {
            adaptive: false, // Prevent random positioning changes
            roundOffsets: true // Prevent sub-pixel gaps
          }
        }
      ]
    },
    // Accessibility configurations - aria handled automatically by Tippy.js v6
    aria: {
      content: 'describedby',
      expanded: 'auto'
    }
  };

  /**
   * Safely check if Tippy.js is available
   * @returns {Boolean} Whether Tippy.js is available
   */
  function isTippyAvailable() {
    return typeof tippy === 'function';
  }

  /**
   * Sanitize tooltip content to prevent XSS.
   * @param {string} content - Raw tooltip content
   * @returns {string} - Sanitized content safe for innerHTML
   */
  function sanitizeTooltipContent(content) {
    if (content == null || typeof content !== 'string') return '';
    if (typeof DOMPurify !== 'undefined' && typeof DOMPurify.sanitize === 'function') {
      return DOMPurify.sanitize(content, { FORBID_ATTR: ['style'] });
    }
    var div = document.createElement('div');
    div.textContent = content;
    return div.innerHTML;
  }

  // Initialize tooltips for elements
  $.fn.modernTooltip = function(options) {
    const $elements = this;
    
    if (!isTippyAvailable()) {
      // We expect Tippy.js to be loaded by now, but just in case
      return this;
    }
    
    const config = $.extend({}, defaultConfig, options);
    
    return $elements.each(function() {
      const $element = $(this);
      
      // Skip if already initialized
      if ($element.data('tippy-instance')) {
        return;
      }
      
      let tooltipContent = $element.attr('title') || $element.attr('data-original-title') || $element.data('tooltip-content') || $element.val() || '';

      // Skip initialization if tooltip content is empty to avoid showing broken popper
      if (!tooltipContent || !tooltipContent.trim()) {
        return;
      }

      // SECURITY: Always sanitize tooltip content to prevent XSS. Strips scripts/event handlers while preserving safe HTML.
      tooltipContent = sanitizeTooltipContent(tooltipContent);

      // Skip if content becomes empty or only empty HTML tags after sanitization (e.g. <div></div>)
      var tmp = document.createElement('div');
      tmp.innerHTML = tooltipContent;
      if (!(tmp.textContent || '').trim()) {
        return;
      }

      const tooltipClass = $element.data('tooltip-class') || '';
      
      // Store original title and remove it to prevent native tooltip
      if ($element.attr('title')) {
        $element.attr('data-original-title', $element.attr('title')).removeAttr('title');
      }

      // Get placement from data attribute or config
      const placement = $element.data('force-placement') || config.placement;
      
      // Handle RTL direction
      let finalPlacement = placement;
      if ($("html").attr("dir") === "rtl") {
        // Map placements for RTL
        const rtlPlacementMap = {
          'right': 'left',
          'left': 'right',
          'top-start': 'top-end',
          'top-end': 'top-start',
          'bottom-start': 'bottom-end',
          'bottom-end': 'bottom-start'
        };
        
        if (rtlPlacementMap[placement]) {
          finalPlacement = rtlPlacementMap[placement];
        }
      }

      try {
        // Create Tippy instance with better error handling
        let instance;
        const tippyOptions = {
          content: tooltipContent,
          placement: finalPlacement,
          arrow: true,
          animation: config.animation,
          delay: config.delay,
          duration: config.duration,
          interactive: config.interactive,
          allowHTML: config.allowHTML,
          appendTo: config.appendTo,
          zIndex: config.zIndex,
          theme: config.theme,
          offset: config.offset,
          aria: config.aria,
          popperOptions: config.popperOptions,
          // Enable keyboard navigation for interactive tooltips
          trigger: config.interactive ? 'mouseenter focus click' : 'mouseenter focus',
          onMount(instance) {
            // Add custom classes
            if (tooltipClass) {
              instance.popper.classList.add(...tooltipClass.split(' '));
            }
            
            // Dispatch an event for other code to hook into
            $element.trigger('tooltip:mounted', [instance]);
          },
          onShow(instance) {
            const box = instance.popper.querySelector('.tippy-box');
            const contentEl = box && box.querySelector('.tippy-content');
    
            if (!box || !contentEl) return;

            const hasNewline = contentEl.textContent.includes('\n') || contentEl.innerHTML.includes('<br') || contentEl.textContent.length > 30;

            if (hasNewline) {
              box.classList.add('tippy-large');
            } else {
              box.classList.remove('tippy-large');
            }

            $element.trigger('tooltip:show', [instance]);
          },
          onHide(instance) {
            $element.trigger('tooltip:hide', [instance]);
          }
        };
        
        const tippyResult = tippy(this, tippyOptions);
        
        // Handle both array returns and single instance returns
        if (Array.isArray(tippyResult)) {
          [instance] = tippyResult;
        } else if (tippyResult && typeof tippyResult === 'object') {
          instance = tippyResult;
        } else {
          throw new Error('Tippy did not return a valid instance');
        }

        // Store the tippy instance for future reference
        $element.data('tippy-instance', instance);

      } catch (e) {
        // Only log error in debug mode
        if (window.debugMode) {
          console.error('Failed to initialize tooltip for element', this, e);
        }
      }
    });
  };

  // Helper methods
  $.fn.modernTooltip.show = function() {
    const instance = $(this).data('tippy-instance');
    if (instance) {
      instance.show();
    }
    return this;
  };

  $.fn.modernTooltip.hide = function() {
    const instance = $(this).data('tippy-instance');
    if (instance) {
      instance.hide();
    }
    return this;
  };

  $.fn.modernTooltip.disable = function() {
    const instance = $(this).data('tippy-instance');
    if (instance) {
      instance.disable();
    }
    return this;
  };

  $.fn.modernTooltip.enable = function() {
    const instance = $(this).data('tippy-instance');
    if (instance) {
      instance.enable();
    }
    return this;
  };

  // Auto-initialize tooltips on page load
  function initializeTooltips() {
    if (tooltipsInitialized) {
      return;
    }
    
    if (isTippyAvailable()) {
      // Target all elements with tooltip class
      $('.tooltip').modernTooltip();
      tooltipsInitialized = true;
    }
  }

  // Initialize on DOM ready
  $(document).ready(function() {
    initializeTooltips();
    
    // Use MutationObserver to initialize tooltips on dynamically added elements
    if (typeof MutationObserver !== 'undefined') {
      const observer = new MutationObserver(function(mutations) {
        mutations.forEach(function(mutation) {
          if (mutation.addedNodes.length) {
            const $added = $(mutation.addedNodes)
                .find('.tooltip')
                .add($(mutation.addedNodes).filter('.tooltip'))
                .filter((_, el) => !$(el).data('tippy-instance'));
            if ($added.length) {
              $added.modernTooltip();
            }
          }
        });
      });

      const classOrTitleObserver = new MutationObserver(function(mutations) {
        // Map to maintain unique elements to avoid duplicate processing
        const tooltipElements = new Map();
        const titleElements = new Map();
        
        mutations.forEach(function(mutation) {
          if (mutation.type === 'attributes' && mutation.attributeName === 'class') {
            const element = mutation.target;
            tooltipElements.set(element, true);
          }
          if (mutation.type === 'attributes' && mutation.attributeName === 'title') {
            const element = mutation.target;
            $(element).hasClass('tooltip') && titleElements.set(element, true);
          }
        });
        
        tooltipElements.forEach((_, element) => {
          const $element = $(element);
          const hasTooltipClass = $element.hasClass('tooltip');
          const tippyInstance = $element.data('tippy-instance');

          if (hasTooltipClass) {
            if (!tippyInstance) {
              // If element now has tooltip class and is not initialized, initialize it
              $element.modernTooltip();
            } else if (tippyInstance && tippyInstance.state && tippyInstance.state.isEnabled === false) {
              // If tooltip exists but is disabled, re-enable it
              tippyInstance.enable();
            }
          } else if (!hasTooltipClass && tippyInstance) {
            // If element no longer has tooltip class but is initialized, disable the tooltip
            tippyInstance.disable();
          }
        });

        titleElements.forEach((_, element) => {
          const $element = $(element);
          const title = $element.attr('title');
          if (title && !$element.attr('data-original-title')) {
            $element.attr('data-original-title', title);
            $element.removeAttr('title');
            const tippyInstance = $element.data('tippy-instance');
            if (tippyInstance) {
              const sanitized = sanitizeTooltipContent(title);
              if (!sanitized.trim()) {
                tippyInstance.disable();
              } else {
                tippyInstance.setContent(sanitized);
              }
            }
          }
        });
      });
      
      observer.observe(document.body, { childList: true, subtree: true });
      classOrTitleObserver.observe(document.body, { attributes: true, attributeFilter: ['class', 'title'], subtree: true });
    }
  });

})(window.jQuery);