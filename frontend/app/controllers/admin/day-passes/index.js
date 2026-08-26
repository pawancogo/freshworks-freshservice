import Controller from '@ember/controller';
import { inject as service } from '@ember/service';

export default class AdminDayPassesIndexController extends Controller {
  @service intl;

  get breadcrumbs() {
    return [
      {
        title: this.intl.t("fs.day_pass_management.title"),
        testId: "day-passes-title"
      }
    ];
  }
}
