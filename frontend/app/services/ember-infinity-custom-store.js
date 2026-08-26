// https://github.com/ember-infinity/ember-infinity#custom-store
// ember-infinity-custom-store remove dependency from Ember Model & use custom model instead.
// type => Ember custom store name

/**
this.infinity.model('custom-model-name', {
	perPage: 10,
	startingPage: 1,
	store: this.emberInfinityCustomStore,
})
 */

import { resolve } from 'rsvp';
import { A } from '@ember/array';
import ArrayProxy from '@ember/array/proxy';
import Service from '@ember/service';
import { getOwner } from '@ember/application';
import { v4 as generateUUID } from "uuid";

function factoryForType(type, store) {
	return getOwner(store).resolveRegistration('model:' + type) || {
		create: (obj) => obj
	};
}

function persistData(type, obj, customStore) {
	const persistentContainer = customStore.get('persistentContainer');
	const Factory = factoryForType(type, customStore);
	const record = Factory.create(obj);
	const id = obj.id;
	if (persistentContainer[type]) {
		return persistentContainer[type].set(id, record);
	}
	persistentContainer[type] = new Map();
	return persistentContainer[type].set(id, record);
}

function getCustomStoreData(type, customStore) {
	return customStore.get('persistentContainer')[type];
}

export default class EmberInfinityCustomStore extends Service {
	/**
	 * holds all models by type
	 * @property persistentContainer
	 */
	persistentContainer = {}

	/**
	 * find objects by id
	 * query method must return a promise so patching in a thennable w/ resolve
	 * Likely your query will request items from your server and the data is hydrated
	 * like the push method below
	 *
	 * @method query
	 * @param {String} type
	 */
	query(type, { per_page = Infinity, page = Infinity } = {}) {
		const containerObjs = this.persistentContainer[type];
		const content = Array.from(containerObjs.values()).slice((page -1)*per_page, (page * per_page));
		const arrProxy = ArrayProxy.create({ content: A(content) });
		return resolve(arrProxy);
	}
	/**
	 * @method push
	 * @param {String} type
	 * @param {Object} obj
	 */
	push(type, obj) {
		const hydrated = persistData(type, obj, this);
		return hydrated.get(obj.id);
	}

	/**
	 * @method pushRecords
	 * @param {String} type
	 * @param {Array} records
	 */
	pushRecords(type, records = [], generateId = false) {
		records.forEach((record) => {
			if(generateId) {
				let newId = generateUUID();
				record.id = newId;
			}
			this.push(type, record);
		})
	}

	queryAll(type) {
		const containerObjs = this.persistentContainer[type];
		const content = Array.from(containerObjs.values());
		const arrProxy = ArrayProxy.create({ content: A(content) });
		return resolve(arrProxy);
	}

	/**
	 * @method removeRecord
	 * @param {String} type
	 * @param {String} recordId
	 */
	 removeRecord(type, recordId) {
		let records = getCustomStoreData(type, this);
		records.delete(recordId);
	}

	/**
	 * @method getRecord
	 * @param {String} type
	 * @param {String} recordId
	 */
	 getRecord(type, recordId) {
		let records = getCustomStoreData(type, this);
		return records.get(recordId);
	}

	/**
	 * @method unshift
	 * @param {String} type
	 * @param {Object} obj
	 */
	unshift(type, record) {
		this.push(type, record); // This will insert the record at the end of the map
		const keyToBeInsertedFirst = record.id;

		const map = this.persistentContainer[type]; // get the existing map object
		const entries = Array.from(map.entries());
		let key, value;

		for ([key, value] of entries) {
			//skip moving the target key
			if (key === keyToBeInsertedFirst) continue;

			//delete
			map.delete(key);
			//re-insert
			map.set(key, value);
		}
	}

	/**
	 * @method unshiftRecords
	 * @param {String} type
	 * @param {Array} records
	 */
	unshiftRecords(type, records = []) {
		records.forEach((record) => {
			this.unshift(type, record);
		})
	}

  /**
   * @method flushRecords
   * @param {String} type
   */
  flushRecords(type) {
    this.persistentContainer[type] = new Map();
  }

  /**
   * 
   */
  peekRecord(type, id){
    const persistentContainer = this.get('persistentContainer');
    if (persistentContainer && persistentContainer[type]) {
      return persistentContainer[type].get(id);
    }
    return null;
  }

  /**
   * 
   */
  unloadRecord(type, obj){
    const persistentContainer = this.get('persistentContainer');
    if (!(persistentContainer && persistentContainer[type])) {
      return null;
    }
    return persistentContainer[type].delete(obj.id);
  }
}