import AdminDevopsToolsIndexRoute from '../index';

export default class AdminDevopsToolsEditRoute extends AdminDevopsToolsIndexRoute {
    model(params) {
        return params;
    }
}
