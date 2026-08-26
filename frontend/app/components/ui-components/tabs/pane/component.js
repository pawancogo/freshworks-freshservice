/* eslint-disable ember/no-observers */
import Component from '@ember/component';
import { computed, observer, get, set } from '@ember/object';

export default Component.extend({
  classNameBindings: ['in', 'active'],
  classNames: ['tabs__content__pane'],
  ariaRole: 'tabpanel',
  title: null,
  activeId: null,
  disableTab: false,

  active: computed.reads('isActive'),
  in: computed.reads('active'),

  isActive: computed('activeId', 'elementId', function() {
    return get(this, 'activeId') === get(this, 'elementId');
  }).readOnly(),

  _didRegister: false,

  _registerWithParent() {
    if (!(this._didRegister)) {
      let parent = get(this, 'parent');
      if (parent) {
        parent.registerChild(this);
        this._didRegister = true;
      }
    }
  },

  _unregisterFromParent() {
    let parent = get(this, 'parent');
    if (this._didRegister && parent) {
      parent.removeChild(this);
      this._didRegister = false;
    }
  },

  didReceiveAttrs() {
    this._super(...arguments);
    this._registerWithParent();
  },

  willRender() {
    this._super(...arguments);
    this._registerWithParent();
  },

  willDestroyElement() {
    this._super(...arguments);
    this._unregisterFromParent();
  },

	/*
    This attribute makes sure that the tab content loads only when the tab is active
    and the dom will not re-render every time the tab gets active
  */
	isLoadContent: computed(function () {
		return this.isActive;
	}),

  _showHide: observer('isActive', function() {
    if (get(this, 'isActive')) {
	    set(this, 'isLoadContent', true);
      this.show();
    } else {
      this.hide();
    }
  }),

  show() {
    set(this, 'active', true);
  },

  hide() {
    set(this, 'active', false);
  }
});
