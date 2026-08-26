import Route from '@ember/routing/route';
import { APP_LIST } from 'freshservice/constants/collaboration';

export default class AdminCollaborateShow extends Route {
  model(params) {
    let appObj = APP_LIST.find(app => app.key === params.app_key);
    return appObj.detailsComponent;
  }
}
