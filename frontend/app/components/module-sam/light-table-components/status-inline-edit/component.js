import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { STATUSCODES } from 'freshservice/constants/sam/sam-constants';
import { htmlSafe } from '@ember/template';

export default class StatusInlineEdit extends Component {

	@service flashMessages;

	@service intl;

	@tracked selectedStatus = STATUSCODES[this.args.value];

	@tracked model = this.args.row?.content;

	get applicationStatus() {
	  return Object.values(STATUSCODES).slice(1);
	}

    @action
	onStatusChange(selected) {
	  this.model.status = selected.key;

	  this.model.save({adapterOptions: {
		inlineEdit: true
	  }}).then(() => {
	    this.selectedStatus = selected;
	  }).catch((error) => {
	    this.model.rollbackAttributes();
	    let errorMsg = this.intl.t('fs.errors.something_went_wrong');
	    if (error.errors && error.errors[0]?.detail?.code === 'application_ignore_status_change_restricted') {
	        errorMsg=htmlSafe(this.intl.t('fs.applications.detail.ignore_status_change_restricted', {count: 1}));
	    }
	    this.flashMessages.danger(errorMsg);
	  });
	}
}
