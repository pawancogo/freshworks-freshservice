import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { set } from '@ember/object';

export default class ManagedByEdit extends Component {

	@service flashMessages;

	@service intl;

	@service fetch;

	@tracked model = this.args.row.content;

	@tracked hostUrl = this.fetch.host;

	constructor() {
		super(...arguments);

		if (this.model.managedBy) {
			/* 	
				we do this as the managed by users name is available with a different key value
				in index/search calls
			*/
			set(this, 'model.managedBy.value', this.model.managedBy.name);
		}
	}

	// we send the update method so that we can hit the save call on change of the dropdown value 
    @action
	update(model, property, selected) {

	  model[property] = selected;

	  model.save({adapterOptions: {
		inlineEdit: true
	  }}).catch(() => {
	    model.rollbackAttributes();
	    this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
	  });
	}
}
