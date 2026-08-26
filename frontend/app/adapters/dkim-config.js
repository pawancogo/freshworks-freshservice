import ApplicationAdapter from './application';

export default class DkimConfigAdapter extends ApplicationAdapter {
    urlForQuery() {
    	return `${this.host}/dkim-configs`;
    }
}
