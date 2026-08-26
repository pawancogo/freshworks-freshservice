/* eslint-disable ember/no-observers */


import Component from '@ember/component';
import TabPane from './pane/component';
import { A } from '@ember/array';
import { computed, get, set, getProperties, observer } from '@ember/object';
import { next } from '@ember/runloop';
import { inject as service } from '@ember/service';
import { schedule } from '@ember/runloop';

export default Component.extend({
  classNames: ['tabs'],
  type: 'tabs',
  titlePosition: '0',
  activeTabIndex: null,
  didActiveIndexRendered: false,
  hashLinkNavigation: false,
  navItems: null,
  isActiveId: null,
	router: service(),
  activeId: computed.oneWay('childPanes.firstObject.elementId'),

  children: null,

  registerChild(child) {
    schedule('actions', this, function() {
      get(this, 'children').addObject(child);
    });
  },

  removeChild(child) {
    get(this, 'children').removeObject(child);
  },

  childPanes: computed.filter('children', function(view) {
    return view instanceof TabPane;
  }),

  /*
    Observer used for navItems so as to update the same only on next render cycle.
    Else "multiple render in single cycle" error will be thrown by ember
  */
  observeNav: observer('childPanes.@each.{elementId,title,testId,disableTab,tabIcon,paneItemClass,count,showCount,showEmptyCount}', function() {
    let items = A();

    get(this, 'childPanes').forEach((pane) => {
			// eslint-disable-next-line ember/no-get
      let item = getProperties(pane, 'elementId', 'title', 'testId', 'disableTab', 'tabIcon', 'paneItemClass', 'count', 'showCount', 'showEmptyCount', 'callbackFn', 'showEllipsis', 'hintText', 'tabNavImgUrl', 'tabSelected', 'tabEditable', 'showWarning');
      items.pushObject(item);
    });

    next(() => {
      if(!this.isDestroyed) {
        set(this, 'navItems', items);
        set(this, 'isActiveId', this.activeId);
      }
    });

  }),


  /*
    TODO: remove this and above observer and make isActiveId, navItems and activeTabIndex as computed
    Adding an observer here as isActiveId is not a computed property
    and we need to observe the change in the url in case of url navigation
  */
  observeUrlNav: observer('router.currentRoute', function() {
    if(get(this, 'urlNavigation')) {
      let activeId = this.router.currentRoute.localName == 'index' ? this.baseTabUrl : this.router.currentRoute.localName;
      let activeIndex = get(this, 'childPanes').findIndex((pane) => pane.elementId === activeId);

      set(this, 'activeId', activeId);
      set(this, 'isActiveId', activeId);
      set(this, 'activeTabIndex', activeIndex);
		}
  }),

  init() {
    this._super(...arguments);
    set(this, 'children', A());

    set(this, '_oldActiveTabIndex', get(this, 'activeTabIndex'));
		set(this, 'isActiveId', this.activeId);

    if(get(this, 'hashLinkNavigation')) {
      let newHashUrl = window.location.hash.replace('#','');
      if(!get(this, 'activeId') && newHashUrl.length) {
        set(this, 'activeId', newHashUrl);
      }

      set(this, 'hashFnRef', this.updateActiveTabId.bind(this));

      window.addEventListener('hashchange', this.hashFnRef);
		}

		if(get(this, 'urlNavigation')) {
			//This blocks sets the baseTabUrl as the landing url.
			set(this, 'activeId', this.router.currentRoute.localName == 'index' ? this.baseTabUrl : this.router.currentRoute.localName);
		}

  },

  didRender () {

    this._super(...arguments);
    let activeTabIndex = get(this, 'activeTabIndex');
    if (activeTabIndex && !get(this, 'didActiveIndexRendered')) {
      let flag = this.changeActiveTabIndex(activeTabIndex);
      if (flag) {
        set(this, 'didActiveIndexRendered', true);
      }
    }
  },

  didUpdateAttrs() {

    this._super(...arguments);
    let oldTabIndex = get(this, '_oldActiveTabIndex');
    let newTabIndex = get(this, 'activeTabIndex');
    if (oldTabIndex !== newTabIndex) {
      set(this, '_oldActiveTabIndex', newTabIndex);
      this.changeActiveTabIndex(newTabIndex);
    }
  },

  updateActiveTabId() {
    let newHashUrl = window.location.hash.replace('#','');
    let tabIdByHashIndex = -1;

    A(get(this, 'childPanes')).find((pane, index) => {
      if(pane.elementId === newHashUrl)
        tabIdByHashIndex = index;
    });

    if(((tabIdByHashIndex > -1) && get(this, 'isActiveId') !== newHashUrl)) {
      this.send('select', newHashUrl);
    }
  },

  willDestroyElement() {
    window.removeEventListener('hashchange', this.hashFnRef);
  },

  actions: {
    select(id, disableTab, evnt) {
      if(evnt && !get(this, 'hashLinkNavigation')) evnt.preventDefault();

			if(evnt && get(this, 'urlNavigation')) {
				//Route based Tab navigation, transitionTo is used to switch between tabs
				let destinationRoute = `${this.router.currentRoute.parent.name}.${id}`
        this.router.transitionTo(destinationRoute, this.tabQueryParam);
			} else if (!disableTab) {
        let previous = get(this, 'isActiveId');

        if (get(this, 'onChange')(id, previous, evnt) !== false) {
          set(this, 'isActiveId', id);
          set(this, 'activeId', id);
          // setting active index
          let activeIndex = get(this, 'childPanes').findIndex((pane) => pane.elementId === get(this, 'isActiveId'));
          set(this, 'activeTabIndex', activeIndex);
        }
      }
      get(this, 'childPanes').forEach((pane) => {
        if(pane.elementId === id) {
          pane.callbackFn?.();
        }
      });
    }
  },

  onChange() {},

  changeActiveTabIndex(index) {
    let childPane = get(this, 'childPanes')[index];
    if (childPane) {
      let { elementId, disabled } = childPane;
      this.send('select', elementId, disabled);
      return true;
    }
    return false;
  }
});
