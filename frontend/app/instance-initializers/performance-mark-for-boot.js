import ENV from 'freshservice/config/environment';

export function initialize() {
  if(ENV.environment != 'test' && window.FW_RUM) {
    window.FW_RUM.trackEventOnce('EmberLoadTime').markEnd().send();
  }
}

export default {
  name: 'performance-mark-for-boot',
  after: 'bootstrap',
  initialize
};
  