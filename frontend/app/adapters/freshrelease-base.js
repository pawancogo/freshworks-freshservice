import ApplicationAdapter from './application';

export default class FreshreleaseBaseAdapter extends ApplicationAdapter {

    get host() {
        return `${super.host}/freshrelease/settings`;
    }
}
