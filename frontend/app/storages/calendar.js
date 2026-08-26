import StorageObject from 'ember-local-storage/local/object';

const Storage = StorageObject.extend();
Storage.reopenClass({
  initialState() {
    return {
			work: {
				entity_type: 'all',
			},
			user_id: null,
			group_id: null,
			agent_group_tab: 'agent'
		};
  }
});

export default Storage;
