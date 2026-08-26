import TableHeaderAdapter from 'freshservice/Class/adapters/table-header';
import { AMS_NAMESPACE } from 'freshservice/constants/ams/common';

export default class AlertTableHeaderAdapter extends TableHeaderAdapter {

	module = 'alert-filter';

	get host() {
		return `${super.host}/${AMS_NAMESPACE}`;
	}

	urlForFindAll() {
		return super.urlForFindAll(this.module);
	}

	urlForQuery() {
		return super.urlForQuery(this.module);
	}

}
