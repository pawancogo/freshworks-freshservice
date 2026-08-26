import Modifier from 'ember-modifier';

import PeriodicExecutor from 'freshservice/Class/PeriodicExecutor';
/**
  * Modifier used to call provided callback after each given interval repeatedly.
  * Usually used for update view for relative times like (few seconds or few minutes ago).
  *
  ** @param {number} interval
  ** @defaultValue PERIODIC_EXECUTOR_DEFAULT_INTERVAL (10000ms/10s)
  *  callback will be again called after this interval repeatedly .
  *
  ** @param {boolean} paused
  *  if given as false, periodicExecutor will stop,
  * used when dom is hidden but not destroyed from dom, so need to pause interval.
  *
  * ```hbs
  * <div  {{periodic-view-resync [Component Function] }} > </div>
  * 1 second interval example
  * <div  {{periodic-view-resync [Component Function] interval={{1000}} }} > </div>
  * <div  {{periodic-view-resync [Component Function] paused={{true}} }} > </div>
  * ```
 */

export default class PeriodicViewResyncModifier extends Modifier {
  periodicExecutor;
  get callback() {
    return this.args.positional[0];
  }

  didInstall() {
    this.setup()
  }

  setup() {
    if(!this.periodicExecutor) {
      this.periodicExecutor = new PeriodicExecutor(this.callback, this.args.named.interval);
    }
    this.periodicExecutor.startTimer();
  }

  didUpdateArguments() {
    if (this.args.named.paused) {
      this.periodicExecutor.stopTimer();
    } else {
      this.setup();
    }
  }

  willRemove() {
    this.periodicExecutor.stopTimer();
    this.periodicExecutor = null;
  }
}
