import ApplicationSerializer from './application';
import { inject as service } from '@ember/service';
import { AUDIENCE_STRINGS } from 'freshservice/constants/dashboard/announcement-widget';

export default class AnnouncementSerializer extends ApplicationSerializer {
  @service currentAccount;

	attrs = {
    currentDateTime: {
      serialize: false
    }
  }

	serialize(snapshot, options) {
		let json = super.serialize(snapshot, options);

        // Need to re assign the resend_email prop gdue to ember won't the same state without updating the property.
        // But here we need to send the prop even it is not updated.
        if(snapshot.attr('resendEmail') && json.resend_email == undefined) {
            json.resend_email = true;
        }

        (json.resend_email === false) && delete json.resend_email;

        // To be safer side we are removing the is_read property from the params.
        // Because property won't allow in the backend, it will return error.
        delete json.is_read;

      const visibility = snapshot.attr('visibility');

      // don't send group/department ids when visibility is not grouped visibility, backend will throw error when sent
      if (visibility !== AUDIENCE_STRINGS.GROUPED_VISIBILITY) {
        delete json.agent_group_ids;
        delete json.group_ids;
        delete json.department_ids;
        delete json.grouped_visibility_options;
      }
      else {
        /*
         * set group ids to null when groups option is selected in serializer, 
         * setting the group ids to null in the component may have issues with persisting data when navigating between tabs
         */
        const { agents, requesters } = snapshot.record;

        if (agents !== AUDIENCE_STRINGS.GROUPS) {
          json.agent_group_ids = null;
        }
    
        if (requesters !== AUDIENCE_STRINGS.GROUPS) {
          json.group_ids = null;
        }
      }

		return json;
	}
}
