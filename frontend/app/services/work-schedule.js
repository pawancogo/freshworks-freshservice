import Service from '@ember/service';
import ArrayProxy from '@ember/array/proxy';

import { A } from '@ember/array';
import { inject as service } from '@ember/service';

export default class WorkScheduleService extends Service {
  @service fetch;
  @service router;

  /**
   * Fetches work schedule Id from route
   * @return {number} work schedule id 
  */
  getWorkScheduleId() {
    if (this.router.currentRoute) {
      return this.router.currentRoute.params.schedule_id;
    }
  }

  /**
   * Fetches work schedule members from inifinity Model
   * @return {ArrayProxy} work schedule response
  */
  fetchWorkScheduleMembers(model, infinityModelOptions) {
    return this.workScheduleMembers(infinityModelOptions);
  }

  async workScheduleMembers(infinityModelOptions) {
    let params = new URLSearchParams({
      page: infinityModelOptions.page,
      per_page: infinityModelOptions.per_page
    }).toString();

    let apiPath = `work-schedules/${infinityModelOptions.id}/members?${params}&type=${infinityModelOptions.type}`;
    let response = await this.fetch.request(apiPath);
    return ArrayProxy.create({
      content: A(response.members),
      meta: response.meta
    });
  }


}
