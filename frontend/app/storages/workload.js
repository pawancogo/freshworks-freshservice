import StorageObject from 'ember-local-storage/local/object';

const Storage = StorageObject.extend();

Storage.reopenClass({
  initialState() {
    return {
			effortView: null,
			entityFilters: null,
			optOutAgentTimezone:[],
			recentFilters:{}
		};
  }
});

export default Storage;
