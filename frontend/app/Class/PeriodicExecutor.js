import { task, timeout } from 'ember-concurrency';
import { PERIODIC_EXECUTOR_DEFAULT_INTERVAL } from 'freshservice/constants/app-constants';
import Ember from 'ember';

export default class PeriodicExecutor {
    callback;
    intervalDuration;
    timerTaskInstance;

    constructor(callback, duration) {
        this.callback = callback || null;
        this.intervalDuration = duration || PERIODIC_EXECUTOR_DEFAULT_INTERVAL;
        this.timerTaskInstance = null;
    }

    @(task(function * () {

		while(!Ember.testing) {
			yield timeout(this.intervalDuration);
			this.callback();
		}

	}).restartable()) runTimer;

    startTimer() {
        if(!this.timerTaskInstance?.isRunning) {
            this.timerTaskInstance = this.runTimer.perform();
        }
    }

    stopTimer() {
        this.timerTaskInstance?.cancel();
    }
}
