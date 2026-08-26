import { run } from '@ember/runloop';

/**
 * All addon selectos.
 */
const CLASS_NAMES = {
  list: 'ui-accordion-list',
  item: 'ui-accordion-item',
  itemExpanded: 'ui-accordion-item-expanded',
  itemDisabled: 'ui-accordion-item-disabled',
  header: 'ui-accordion-header',
  trigger: 'ui-accordion-header-trigger',
  panelWrapper: 'ui-accordion-panel-wrapper',
  panelContent: 'ui-accordion-panel-content',
};

/**
 * Calculates and set's an items open height.
 *
 * @param {Object} item
 * @public
 */
function setOpenHeight({ panelWrapper, panelContent }) {
  let height = panelContent.getBoundingClientRect().height;
  panelWrapper.style.height = `${height}px`;
}

/**
 * Calculates and set's an items closed height.
 *
 * @param {Object} item
 * @public
 */
function setClosedHeight({ panelWrapper }) {
  panelWrapper.style.height = `0px`;
}

/**
 * Attaches an event listener, and when the listener is
 * executed, it removes it immediately.
 *
 * @param {HTMLElement} element
 * @param {String} eventName
 * @param {Function} callback
 * @public
 */
function addEventListenerOnce(element, eventName, callback) {
  element.addEventListener(eventName, function handler(e) {
    run(() => {
      element.removeEventListener(eventName, handler);
      callback && callback(e);
    });
  });
}

export {
  CLASS_NAMES,
  setOpenHeight,
  setClosedHeight,
  addEventListenerOnce,
};
