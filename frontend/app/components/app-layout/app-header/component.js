
// We have excluded this file in production build. Need to revisite this codebase

import { inject as service } from '@ember/service';
import { reads, equal } from '@ember/object/computed';
import Component from '@ember/component';
import { computed, set, get } from '@ember/object';
import { isEmpty } from '@ember/utils';
import { storageFor } from 'ember-local-storage';

export default Component.extend({
  classNames: ['application-header'],
  tagName: 'header',
  store: service(),
  showActions: true,
  warningSeenCached: storageFor('try-higher'),
  shortcutsEnabled: reads('currentUser.shortcutsEnabled'),
  isGetStartedPage: equal('router.currentPath', 'helpdesk.getstarted.index'),
  profileLink: computed(function() {
    return `/profiles/${get(this, 'currentUser.id')}/edit`;
  }),
  adminCheck: computed(function() {
    return (get(this, 'currentUser.isAccountAdmin') || get(this, 'currentUser.isAdmin'));
  }),
  manageTickets: computed(function() {
    return get(this, 'currentUser').hasAbility('manage_tickets');
  }),

  newMenu: computed(function() {
    return [{
        label: get(this, 'intl').t('fs.problem'),
        icon: 'problems',
        link: "/itil/problems/new",
        hasAccess: get(this, 'currentUser').hasAbility('create_problems') || get(this, 'currentUser').hasAbility('manage_problems')
      },
      {
        label: get(this, 'intl').t('fs.change'),
        icon: 'changes',
        link: "/itil/changes/new",
        hasAccess: get(this, 'currentUser').hasAbility('create_changes') || get(this, 'currentUser').hasAbility('manage_changes')
      },
      {
        label: get(this, 'intl').t('fs.release'),
        icon: 'releases',
        link: "/itil/releases/new",
        hasAccess: get(this, 'currentUser').hasAbility('create_releases') || get(this, 'currentUser').hasAbility('manage_releases')
      }
    ];
  }),

  showWarningMessage: computed(function() {
    if (get(this, 'trialSubscription.active')) {
      return 'fd.try-higher.free-trial-plan';
    } else {
      return 'fd.try-higher.explore-plan';
    }
  }),

  warningSeen: computed({
    get() {
      let localCache = get(this, 'warningSeenCached.warningSeen');
      let daysLeft = get(this, 'trialSubscription.days_left');
      return isEmpty(localCache) ? false : (localCache == daysLeft) ? true : false;
    },
    set(_, val) {
      return val;
    }
  }),

  // didInsertElement() {
  //   document.querySelector('div.add-new > div[aria-owns]').removeAttribute('aria-owns');
  // },

  actions: {
    openKeyboardHintsModal() {
      document.getElementsByClassName('keyboardShortcutsModalTrigger')[0].click();
    },
    closeWarning() {
      set(this, 'warningSeen', true);
      let daysLeft = get(this, 'trialSubscription.days_left');
      set(this, 'warningSeenCached.warningSeen', daysLeft);
    },

    addNew(ref) {
      let modalObj = {};
      modalObj.options = {
        showModalClose: true,
        closeOnEscapse: false,
        closeOnOutSideClick: () => {}
      };
      if (ref === 'contact') {
        modalObj.options.template = 'module-contacts/contact-form';
        modalObj.data = {
          reference: 'create'
        };
      } else if (ref === 'company') {
        modalObj.options.template = 'module-contacts/company-form';
        let store = get(this, 'store');
        modalObj.data = {
          company: store.createRecord('company', { customFields: {} }),
          fields: store.findAll('company-field')
        };
      }
    },
    async toggleShortcuts() {
      let token = get(this, 'currentAccount').getCsrfToken();
      let toggleState = await fetch(`/api/_/agents/${get(this, 'currentUser.id')}/toggle_shortcuts`, {
        method: 'PUT',
        credentials: 'include',
        headers: {
          'X-CSRF-Token': token,
          'Content-Type': 'application/json; charset=utf-8'
        }
      }).then(res => res.json()).then(res => {
        return res.data.agent_preferences.shortcuts_enabled;
      });
      set(this, 'currentUser.shortcutsEnabled', toggleState);
    },
    keyboardHelp() {
      let modalObj = {};
      modalObj.options = {
        template: 'app-components/app-shortcuts-help',
        size: 'xxlarge',
        spinner: false,
        showModalClose: true,
        className: 'keyboard-shortcuts'
      };
      get(this, 'overlay').open(modalObj);
    },
    goToNewTicket() {
      get(this, 'router').transitionTo('helpdesk.tickets.new');
    },

    exploreRedirect() {
      get(this, 'router').transitionTo('helpdesk.admin.explore');
    },

    openProductUpdatesModal() {
      set(this, 'iframeSource', 'https://customer-update.freshservice.com/support/home?namePass=' + get(this, 'currentUser.record.contact.name'));
      set(this, 'showIframeLoader', true);
      document.getElementsByClassName('productUpdatesTrigger')[0].click();
    }
  }
});
