import ApplicationAdapter from './application';

import { inject as service } from '@ember/service';
import { loc } from "@ember/string";

import { BOARD_TICKETS_URL } from 'freshservice/constants/board/common';

export default class TicketAdapter extends ApplicationAdapter {
	@service('request-header') requestHeaderService;

	get headers() {
		return this.requestHeaderService.headers;
	}

	/*
	 * NOTE :
	 * - Currently, `/adapters/application.js` has a bug in the non-GET API flows, where the request headers are being
	 *   overwritten accidentally with new values, and thus losing the intentionally added headers like 'Accept-Language' which is required to get the correct custom translations.
	 *
	 * - For now, this bug is being fixed only in the required places (viz ticket & problem adapters) and not at the application adapter level due to the high testing impacts.
	 *
	 * - Follow up task will be queued up to do the overall cleanups.
	*/
	ajaxOptions(url, type, options) {
		let hash = super.ajaxOptions(url, type, options);
		if (type !== 'GET') {
			hash.headers = { ...hash.headers, ...this.headers };
		}
		return hash;
	}

	urlForQuery(query) {
		if(query.board_view){//For kanban
			const boardTicketsUrl = loc(BOARD_TICKETS_URL, [this.host]);
			delete query.board_view;
			return boardTicketsUrl;
		} else if(query?.adapterOptions?.url) {
			const url = query.adapterOptions.url;
			delete query.adapterOptions;
			return `${this.host}/${url}`;
		}

		return super.urlForQuery(...arguments);
	}
}
