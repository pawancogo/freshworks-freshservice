import ApplicationAdapter from './application';
import { API_URLS } from 'freshservice/constants/common/time-entries';

export default class TimeEntryFormFieldAdapter extends ApplicationAdapter {
	urlForFindAll() {
		return `${this.host}/${API_URLS.fetchFields}`;
	}
}
