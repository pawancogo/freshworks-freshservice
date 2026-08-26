
// We have excluded this file in production build. Need to revisite this codebase

import { or, reads } from '@ember/object/computed';
import Component from '@ember/component';
import { inject as service } from '@ember/service';

export default Component.extend({
  currentPortal: service(),
  classNames: ['logo-bg'],
  imageUrl: or('portal.attachment_url', 'defaultURL'),
  helpdeskName: reads('accountData.helpdeskName'),
});
