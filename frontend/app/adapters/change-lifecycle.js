import ApplicationAdapter from './application';

export default class ChangeLifecycleAdapter extends ApplicationAdapter {
  urlForFindRecord(id, modelName, snapshot) {
    let opts = snapshot?.adapterOptions;
    return `${this.host}/ws/${opts.workspaceId}/change_management/${id}?include=state_info`;
  }
}