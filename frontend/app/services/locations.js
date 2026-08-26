/* eslint-disable no-console */

import Service, { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { computed } from '@ember/object';

/**
 * Service: class LocationsService
 *
 * A common service that acts as a single layer to
 * fetch and retrieve locations
 */
export default class LocationsService extends Service {
    @service store;
    @service currentAccount;

    /**
     * @public
     */
    get choices() {
        return this.store.peekAll('location')
                .toArray()
                .map(({id, name, level}) => ({id, name, level}));
    }

    /**
     * @public
     */
    get isRunning() {
        return this._fetchLocationsTask.isRunning;
    }

    @computed('_fetchLocationsTask.lastPerformed.isFinished')
    get isFinished() {
        return this._fetchLocationsTask?.lastPerformed?.isFinished ?? true;
    }

    /**
     * @public
     * 
     * Should be called if needed to fetch the location
     */
    fetch() {
        if(!this.taskInstance) {
            this.taskInstance = this._fetchLocationsTask.perform();
        }

        return this.taskInstance;
    }

    /**
     * @private
     *
     * Should not be invoked from outside.
     */
    @task(function* () {
        yield this.store.findAll('location')
                .catch(() => {
                    /* eslint-disable no-console */
                    console.error('Failed to fetch locations');
                });
    }).drop()
    _fetchLocationsTask;
}

