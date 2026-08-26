import Component from '@ember/component';
import { get, action } from '@ember/object';
import { run } from '@ember/runloop';
import { capitalize } from '@ember/string';

export const GRID_STACK_EVENTS = [
  'dragstart',
  'dragstop',
  'resizestart',
  'resizestop',
  'added',
  'change',
  'enable',
  'removed'
];

export default class GridStackComponent extends Component {
  /**
   * @property {Array} classNames
   */
  classNames = ['grid-stack'];

  /**
   * @property {Boolean} gridStackContainer - used by child components to find this component
   */
  gridStackContainer = true;

  /**
   * https://github.com/troolee/gridstack.js/tree/master/doc#api
   * @property {Object} gridStack - reference to gridstack object
   */
  gridStack = null;

  /**
   * @property {Object} gridStackInstance - reference to gridstack instance
   */
  gridStackInstance = null;

  /**
   * @property {Array} subscribedEvents - List of events for which event handlers were set up
   */
  subscribedEvents = [];

  /**
   * @method didInsertElement
   */
  didInsertElement() {
    super.didInsertElement(...arguments);
    this._createGridStack();
  }

  // Overwriting the gridstack default function for overlapping the throttle limit
  constructor() {
		super(...arguments);

    this.gridStackInstance = window.gridstackInstance.GridStack;
    this.gridStackInstance.Engine.prototype.collideCoverage = function(node, o, collides) {
      if (!o.rect || !node._rect)
          return;
      let r0 = node._rect; // where started
      let r = Object.assign({}, o.rect); // where we are
      // update dragged rect to show where it's coming from (above or below, etc...)
      if (r.y > r0.y) {
        r.h += r.y - r0.y;
        r.y = r0.y;
      }
      else {
        r.h += r0.y - r.y;
      }
      if (r.x > r0.x) {
        r.w += r.x - r0.x;
        r.x = r0.x;
      }
      else {
        r.w += r0.x - r.x;
      }
      let collide;

      collides.forEach(n => {
          if (n.locked || !n._rect)
              return;
          let r2 = n._rect; // overlapping target

          let yOver = Number.MAX_VALUE, xOver = Number.MAX_VALUE, overMax = 0.38; // need >50%
          // depending on which side we started from, compute the overlap % of coverage
          // (ex: from above/below we only compute the max horizontal line coverage)
          if (r0.y < r2.y) { // from above
            yOver = ((r.y + r.h) - r2.y) / r2.h;
          } else if (r0.y + r0.h > r2.y + r2.h) { // from below
            yOver = ((r2.y + r2.h) - r.y) / r2.h;
          }

          if (r0.x < r2.x) { // from the left
            xOver = ((r.x + r.w) - r2.x) / r2.w;
          } else if (r0.x + r0.w > r2.x + r2.w) { // from the right
            xOver = ((r2.x + r2.w) - r.x) / r2.w;
          }

          let over = Math.min(xOver, yOver);
          if (over > overMax) {
            overMax = over;
            collide = n;
          }
      });
      return collide;
    }
  }

  /**
   * @method didUpdateAttrs
   */
  didUpdateAttrs() {
    // Reset gridstack to pick up latest option changes
    this._destroyGridStack();
    this._createGridStack();
  }

  /**
   * @method willDestroyElement
   */
  willDestroyElement() {
    super.willDestroyElement(...arguments);
    this._destroyGridStack();
  }

  /**
   * @method _destroyGridstack
   * @private
   */
  _destroyGridStack() {
    let grid = this.gridStack;

    if (grid) {
      this.subscribedEvents.forEach(eventName => grid.off(eventName));
      this.subscribedEvents = [];

      // Use `false` option to prevent removing dom elements, let Ember do that
      grid.destroy(false);

      this.gridStack = null;

      // Remove 'grid-stack-instance-####' class left behind
      [...this.element.classList]
        .filter(x => /grid-stack-instance-\d*/.test(x))
        .forEach(x => this.element.classList.remove(x));
    }
  }

  /**
   * @method _createGridStack
   * @private
   */
  _createGridStack() {
    this.gridStack = this.gridStackInstance.init({ ...this.options }, this.element);

    // Since destroying gridstack disables it,
    // we must manually enable it
    if (!(this.options && this.options.staticGrid)) {
      let grid = this.gridStack;

      this.element.querySelectorAll(`.${grid.opts.itemClass}`).forEach(el => {
        // only enable items that are supposed to mobile
        let noMove = el.getAttribute('data-gs-no-move');
        // let noResize = el.getAttribute('data-gs-no-resize');

        if (!noMove) {
          grid.movable(el, true);
        }

        // if (!noResize) {
        //   grid.resizable(el, true);
        // }
      });
    }

    GRID_STACK_EVENTS.forEach(eventName => {
      let action = get(this, `on${capitalize(eventName)}`);

      if (action) {
        this.gridStack.on(eventName, function() {
          run.scheduleOnce('afterRender', this, action, ...arguments);
        });

        this.subscribedEvents.push(eventName);
      }
    });
  }

  /**
   * @action addWidget - add the provided widget element to the grid
   */
  @action
  addWidget(element) {
    let grid = this.gridStack;
    if (grid) {
      grid.makeWidget(element);
    }
  }

  /**
   * @action removeWidget - remove the provided widget element from the grid
   */
  @action
  removeWidget(element) {
    let grid = this.gridStack;
    if (grid) {
      // Use `false` option to prevent removing dom element, let Ember do that
      grid.removeWidget(element, false);
    }
  }
}
