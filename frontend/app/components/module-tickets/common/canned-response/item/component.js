import Component from '@glimmer/component';

import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { loc } from '@ember/string';

import { MAX_RECENT_CANNED_RESPONSE } from 'freshservice/constants/tickets/bulk-actions';
import { URLS } from 'freshservice/constants/ticket';
import {
	openUrl,
	jsonStringify
} from 'freshservice/utils/common';

/**
 * class ModuleTicketsCommonCannedResponseItem
 *
 * @public
 * @param cannedResponseData : Array of canned response objects
 * @param editableIds: Array of access enabled canned response ids
 * @param update: Action callback to parent
 * @param parseCannedResponsePlaceholders: Boolean
 * 				- `false` for bulk update case
 * 				- `true` for tkt details/new tkt case
 * @param ticketId
 * 	 			- null for new tkt case
 * 				- non-null for tkt details case
 */
export default class ModuleTicketsCommonCannedResponseItem extends Component {
  @service store;
  @service intl;
  @service('tickets') ticketsService;
  @service fetch;

  get cannedResponseData() {
    return this.args.cannedResponseData;
  }

  get editableCannedResponseIds() {
    return this.args.editableIds;
  }

  saveRecentCannedResponseId(cannedResponseId) {
    let recentCannedIds = JSON.parse(this.ticketsService.cannedResponseIds);
    if(!recentCannedIds.includes(cannedResponseId)) {

      let newRecentCannedIds = [];
      newRecentCannedIds.push(cannedResponseId); // add new canned id to the front
      recentCannedIds.forEach(function(recentCannedId) {
        if ((recentCannedId !== cannedResponseId) && newRecentCannedIds.length < MAX_RECENT_CANNED_RESPONSE) {
          newRecentCannedIds.push(recentCannedId);
        }
      });
      this.ticketsService.cannedResponseIds = jsonStringify(newRecentCannedIds);
    }
  }

  hasAccess(cannedResponseId) {
    return this.editableCannedResponseIds?.includes(cannedResponseId);
  }

	@(task(function* (cannedResponseId) {
		//  ticket_id should be included in url to convert placeholders into raw data
		// for inserting into reply/forward/note editors in ticket details.

		const canParsePlaceholders = this.args.parseCannedResponsePlaceholders;
		const ticketId = this.args.ticketId;
		let url;

		if (canParsePlaceholders) {
			if (ticketId) {
				// ticket details page flow
				url = this.intl.formatMessage(URLS.CANNED_RESPONSE_FETCH_TICKET_DETAILS, { id: cannedResponseId, ticketId: +ticketId });
			} else {
				// new ticket flow
				url = this.intl.formatMessage(URLS.CANNED_RESPONSE_FETCH_WITH_PARSE_PLACE_HOLDERS, { id: cannedResponseId, isNewTicket: true });
			}
		} else {
			// bulk update case
			url = this.intl.formatMessage(URLS.CANNED_RESPONSE_SINGLE_FETCH, { id: cannedResponseId });
		}

		let response = yield this.fetch.request(url);
		if (response.canned_response) {
			this.store.pushPayload({ 'cannedResponses': response.canned_response });
			let cannedResponse = this.store.peekRecord('canned-response', cannedResponseId);
			this.args.update({data: cannedResponse, isMLSuggested: this.args.isMLSuggested});
		}

  }).drop())
  fetchAndInsertCannedResponse;

	getWorkspaceName(cannedResponse) {
		const workspace = cannedResponse?.workspace || cannedResponse?.workspaces?.objectAt(0);
		return workspace?.name;
	}

  @action
  warningPrivilegeInfo(cannedResponseId) {
    if(this.hasAccess(cannedResponseId)) {
      return this.intl.t('fs.canned_responses.errors.placeholder_in_replies_with_privilege');
    }
    return this.intl.t('fs.canned_responses.errors.placeholder_in_replies_without_privilege');
  }

  @action
  insertCannedResponse(cannedResponseId) {

    this.fetchAndInsertCannedResponse.perform(cannedResponseId);
    this.saveRecentCannedResponseId(+cannedResponseId);
  }

  @action
  handleClick(cannedResponse) {
    if(cannedResponse.has_validation_errors && this.hasAccess(cannedResponse.id)) {
      openUrl(loc(URLS.CANNED_RESPONSES_EDIT, [cannedResponse.folder_id, cannedResponse.id]), 0, true);
    }
  }

}
