import JourneyBaseAdapter from './journey-base';

export default class JourneyRequestActivityFormFieldAdapter extends JourneyBaseAdapter {
  // modify the url for findAll
  urlForFindAll() {
    return `${this.host}/journeys/requests/activities/filter_fields`;
  }
} 