import { isVisible, create, clickable } from 'ember-cli-page-object';

export default create({
  notificationVisible: isVisible('.notification-with-close-wrapper'),
  closeNotification: clickable('.refresh-notification-close'),
  refreshPage: clickable('.refresh-notification'),
  refreshPageThroughAAR: clickable('.auto-refresh-terminated button'),
  notificationCount: () => {
    return +(document.querySelector('.notification-label b').innerText || '');
  }
});
