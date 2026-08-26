import ApplicationAdapter from './application';

export default class Location extends ApplicationAdapter {
  pathForType() {
    return 'currencies/currency_formats';
  }
}
