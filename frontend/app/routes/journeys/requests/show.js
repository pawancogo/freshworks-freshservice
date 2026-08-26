import Route from '@ember/routing/route';
export default class JourneysShowRoute extends Route {
  /**
   * The display id of the journey request is 
   * used as the model for the route.
   * @param {Object} params 
   * @returns 
   */
  model(params) {
    const model = {
      id: params.id
    }
    return model;
  }
}