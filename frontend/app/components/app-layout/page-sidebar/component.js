import Component from '@ember/component';
import { get } from '@ember/object';

export default Component.extend({
  classNames: ['page-sidebar'],
  // when StickyElement is not used, use this
  classNameBindings: ['stickySidebar:page-sidebar-sticky', 'neutralSidebar:page-sidebar-neutral'],

  didReceiveAttrs() {
    this._super(...arguments);
    get(this, 'updateStickyState')(get(this, 'stickyState'));
  }

});
