import Component from '@glimmer/component';
import { action } from '@ember/object';
import { guidFor } from '@ember/object/internals';
import tippy from 'tippy.js';
import htmlSanitize from 'freshservice/utils/html-sanitize';
import { tracked } from '@glimmer/tracking';
import { reads } from 'macro-decorators';
import { isHTMLSafe } from '@ember/template';

/**
 * TippyTooltipComponent - A flexible tooltip component based on tippy.js
 * 
 * @param {string} [text] - Text content to display in the tooltip
 * @param {string} [targetId] - ID of the element to attach the tooltip to (defaults to the component element)
 * @param {string} [targetMode] - 'parent' to attach to parent element, otherwise attaches to self
 * @param {string} [side] - Tooltip placement ('top', 'bottom', 'left', 'right', 'auto', etc.)
 * @param {boolean} [isShown] - Control visibility manually when provided
 * @param {number} [delay] - Delay before showing the tooltip (in ms)
 * @param {string} [wrapperClass] - Additional CSS class for the tooltip wrapper
 * @param {boolean} [arrow=true] - Whether to show an arrow on the tooltip
 * @param {boolean} [hideOnClick=true] - Whether to hide the tooltip when clicking
 * @param {Array|Function} [offset] - Offset [skidding, distance] or function returning offset
 * @param {boolean} [disabled] - Disable the tooltip entirely
 * @param {Object} [options] - Additional tippy.js options to pass through
 * @param {Function} [onShow] - Callback when tooltip is shown
 * @param {Function} [onHide] - Callback when tooltip is hidden
 * @param {Function} [onMount] - Callback when tooltip is mounted in the DOM
 * @param {*} [tooltipContentDep] - Dependency value that triggers tooltip content update when changed
 */
export default class TippyTooltipComponent extends Component {
  tooltipInstance = null;
  @tracked tooltipHTMLContent = '';
  elementId = this.args.targetId || `tippy-${guidFor(this)}`;
  _onFocus = () => this.tooltipInstance?.show();
  _onBlur = () => this.tooltipInstance?.hide();
  // Store the focusable element to ensure proper cleanup
  _focusableElement = null;

  // RTL placement mapping
  rtlPlacementMap = {
    'right': 'left',
    'left': 'right',
    'top-start': 'top-end',
    'top-end': 'top-start',
    'bottom-start': 'bottom-end',
    'bottom-end': 'bottom-start'
  };

  // Default settings similar to modern-tooltip.js
  defaultConfig = {
    animation: 'fade',
    duration: [300, 250],
    zIndex: 200000, // High z-index to ensure visibility
    interactive: false,
    appendTo: () => document.body,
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

  @reads('args.side', 'auto') placement;

  get isManual() {
    return this.args.isShown !== undefined;
  }

  get isShown() {
    return this.isManual ? this.args.isShown : undefined;
  }

  get content() {
    try {
      let rawContent = '';
      if (this.args.text) {
        let textContent = this.args.text;
        // Convert HTML-safe strings to regular strings
        if (isHTMLSafe(textContent)) {
          textContent = textContent.toString();
        }
        if (textContent && textContent.trim()) {
          rawContent = textContent;
        }
      } else if (this.tooltipHTMLContent) {
        rawContent = this.tooltipHTMLContent;
      }
      // SECURITY: Sanitize to prevent XSS - strips scripts/event handlers while preserving safe HTML
      return rawContent ? htmlSanitize(rawContent) : '';
    } catch (error) {
      if (window.debugMode) {
        console.warn('TippyTooltip: Error processing text content:', error);
      }
      return '';
    }
  }

  @reads('args.delay', 0) delay;

  @reads('args.wrapperClass', '') wrapperClass;

  @reads('args.arrow', true) arrow;

  @reads('args.hideOnClick', true) hideOnClick;

  get offset() {
    const userOffset = this.args.offset;
    if (userOffset) {
      return () => userOffset;
    }
    return [0, 8];
  }

  get isRTL() {
    return document.querySelector('html')?.getAttribute('dir') === 'rtl';
  }

  get finalPlacement() {
    if (!this.isRTL) {
      return this.placement;
    }

    return this.rtlPlacementMap[this.placement] || this.placement;
  }

  @action
  setupTooltip(element) {
    if (this.args.disabled || !this.content) return;

    let target = null;
    if (this.args.targetId) {
      target = document.getElementById(this.args.targetId);
      if (!target) {
        // If targetId is provided but not found, do not show tooltip
        return;
      }
    } else if (this.args.targetMode === 'parent') {
      if (!element.parentElement) {
        // If parent mode but no parent, do not show tooltip
        return;
      }
      target = element.parentElement;
    } else {
      target = element; // self by default
    }

    // Find the first focusable element inside the target
    // This is important for accessibility with tab navigation
    const focusableElement = target.querySelector('button, a, input, select, textarea, [tabindex]:not([tabindex="-1"])');
    const actualTarget = focusableElement || target;
    
    // Store the focusable element for later cleanup
    this._focusableElement = focusableElement;
    
    // Only add focus/blur listeners if not controlled by isShown
    if (focusableElement && !this.isManual) {
      focusableElement.addEventListener('focus', this._onFocus);
      focusableElement.addEventListener('blur', this._onBlur);
    }

    const options = this.args.options || {};
    
    // If isShown is passed, use manual trigger
    const trigger = this.isManual ? 'manual'
      : (options.trigger || (options.interactive ? 'mouseenter focus click' : 'mouseenter focus'));

    try {
        this.tooltipInstance = tippy(actualTarget, {
          content: this.content,
          placement: this.finalPlacement,
          arrow: this.arrow,
          delay: this.delay,
          allowHTML: true,
          offset: this.offset,
          animation: this.defaultConfig.animation,
          duration: this.defaultConfig.duration,
          appendTo: this.defaultConfig.appendTo,
          zIndex: this.defaultConfig.zIndex,
          interactive: this.defaultConfig.interactive,
          popperOptions: this.defaultConfig.popperOptions,
          // Accessibility features - aria handled automatically by Tippy.js v6
          aria: this.defaultConfig.aria,
          trigger,
          hideOnClick: this.hideOnClick,

          // Optional event hooks
          onShow: (instance) => {
            // Check for multiline content and add class for it
            const box = instance.popper.querySelector('.tippy-box');
            const contentEl = box && box.querySelector('.tippy-content');
            
            if (box && contentEl) {
              const hasNewline = contentEl.textContent.includes('\n') || 
                              contentEl.innerHTML.includes('<br') || contentEl.textContent.length > 30;
              if (hasNewline) {
                box.classList.add('tippy-large');
              } else {
                box.classList.remove('tippy-large');
              }
            }

            if (this.args.tooltipClass && box) {
                box.classList.add(this.args.tooltipClass);
            }
            
            if (this.args.onShow) {
              // If args.onShow returns false from this lifecycle method, it will cancel the show. Any other return value will continue the "show" operation.
              return this.args.onShow(instance);
            }
          },
          onHide: this.args.onHide || undefined,
          onMount: (instance) => {        
            if (this.args.onMount) {
              this.args.onMount(instance);
            }
          },

          ...options,
      });

      // If controlled, set initial visibility
      if (this.isManual) {
        if (this.isShown) {
          this.tooltipInstance.show();
        } else {
          this.tooltipInstance.hide();
        }
      }
    } catch (error) {
      // Only log error in debug mode
        if (window.debugMode) {
          console.error('Failed to initialize tooltip for element', actualTarget || this.elementId, error);
        }
    }
  }

  @action
  updateTooltip() {
    if (this.tooltipInstance) {
      let contentToCheck = this.content;
      
      // If disabled or content becomes empty, hide and disable the tooltip to prevent broken empty tooltip
      if (this.args.disabled || !contentToCheck || !contentToCheck.trim()) {
        this.tooltipInstance.hide();
        this.tooltipInstance.disable();
        return;
      }
      
      // Re-enable tooltip if it was previously disabled
      this.tooltipInstance.enable();
      this.tooltipInstance.setContent(this.content);
      if (this.isManual) {
        if (this.isShown) {
          this.tooltipInstance.show();
        } else {
          this.tooltipInstance.hide();
        }
      }
    }
  }

  @action
  captureTooltipContent(element) {
    // This method is called when the tooltip content is initially rendered
    // and when @tooltipContentDep changes to force a content update.
    this.tooltipHTMLContent = element.innerHTML;
    this.updateTooltip();
  }

  @action
  cleanupTooltip() {    
    if (this.tooltipInstance) {
      // Use the stored focusable element instead of searching for it again
      if (this._focusableElement && !this.isManual) {
        // Remove event listeners from the stored focusable element
        this._focusableElement.removeEventListener('focus', this._onFocus);
        this._focusableElement.removeEventListener('blur', this._onBlur);
        this._focusableElement = null;
      }
      
      this.tooltipInstance.destroy();
      this.tooltipInstance = null;
    }
  }
}
