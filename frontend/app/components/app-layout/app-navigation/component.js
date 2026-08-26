
// We have excluded this file in production build. Need to revisite this codebase

import Component from '@ember/component';
import { computed, get, getProperties } from '@ember/object';
import { run } from '@ember/runloop';
import { inject as service  } from '@ember/service';
import keyStrokes from 'freshservice/constants/keyboard-code-enums';

export default Component.extend({
  currentAccount: service(),
  currentUser: service(),
  currentPortal: service(),
  store: service(),
  classNames: ['global-side-nav'],
  navTabs: computed('currentUser.abilities', 'currentAccount.{features,launched}', function() {
    // let [, currentPath] = get(this, 'router.url').split('/');
    // let currentPath = "admin"

    let { currentAccount } = getProperties(this, 'currentAccount', 'currentUser');
    let assetsEnabled = currentAccount.isHamEnabled && this.currentUser.hasAbility('view_ci');
    let softwareEnabled = currentAccount.isSamEnabled && this.currentUser.hasAbility('view_ci');
    let contractsEnabled = currentAccount.hasFeature('contract') && get(this, 'currentUser').hasAbility('view_contracts');
    let hasManageTicketsPerm = get(this, 'currentUser').hasAbility('manage_tickets');

    let reportsEnabled = get(this, 'currentUser').hasAbility('view_reports') || get(this, 'currentUser').hasAbility('view_default_ticket_reports')
    let freshVisualsEnabled = currentAccount.hasFeature('freshvisuals') && get(this, 'currentUser').hasAbility('view_itil_advanced_reports');

    // let assetEnabled = currentAccount.
    return [{
        label: this.intl.t('fs.shortcuts.goto_tab.dashboard'),
        icon: 'dashboard',
        link: "/a/dashboard",
        hasAccess: hasManageTicketsPerm
      },
      {
        label: this.intl.t('fs.modules.tickets'),
        icon: 'tickets',
        link: '#',
        hasDropdown: hasManageTicketsPerm,
        hasAccess: hasManageTicketsPerm,
        dropdownChoices: [{
            label: 'fs.modules.tickets',
            link: '/a/tickets',
            icon: 'tickets'
          }, {
            label: 'fs.kanban_board.title',
            link: '/a/tickets/board',
            icon: 'kanban-board'
          }
        ]
      },
      {
        label: this.intl.t('fs.modules.problems'),
        icon: 'problems',
        link: '/a/problems',
        hasAccess: get(this, 'currentUser').hasAbility('view_problems')
      },
      {
        label: this.intl.t('fs.modules.changes'),
        icon: 'changes',
        link: '/a/changes',
        hasAccess: get(this, 'currentUser').hasAbility('view_changes')
      },
      {
        label: this.intl.t('fs.modules.releases'),
        icon: 'releases',
        link: '/itil/releases',
        hasAccess: get(this, 'currentUser').hasAbility('view_releases')
      },
		  //TODO: Need to remove after alert ingetion enabled to all users.
      {
        label: this.intl.t('fs.ams.short_title'),
        icon: 'alert',
        class: 'alert-icon',
        link: '/a/alerts',
        hasAccess: get(this, 'currentUser').hasAbility('view_alerts') && get(this, 'currentAccount').hasFeature('alert_management')
      },
      {
        label: this.intl.t('fs.common.assets'),
        icon: 'asset',
        link: '#',
        hasDropdown: assetsEnabled ? (contractsEnabled || softwareEnabled) : (contractsEnabled && softwareEnabled),
        hasAccess: assetsEnabled || softwareEnabled || contractsEnabled,
        dropdownChoices: [{
            label: 'fs.shortcuts.goto_tab.inventory',
            link: '/cmdb/items',
            icon: 'inventory'
          }, {
            label: 'fs.shortcuts.goto_tab.software',
            link: '/a/applications',
            icon: 'software'
          },
          {
            label: 'fs.shortcuts.goto_tab.contracts',
            link: '/cmdb/contracts/filter/active',
            icon: 'contracts'
          }
        ]
      },
      {
        label: this.intl.t('fs.projects.title'),
        icon: 'projects',
        link: '/a/projects',
        hasAccess: get(this, 'currentUser').hasAbility('view_projects')
      },
      {
        label: this.intl.t('fs.shortcuts.goto_tab.solutions'),
        icon: 'solutions',
        class: 'solutions-icon',
        link: '/a/solutions/articles/filters/all_articles',
        hasAccess: get(this, 'currentUser').hasAbility('view_solutions')
      },
      {
        label: this.intl.t('fs.shortcuts.goto_tab.reports'),
        icon: 'reports',
        link: '#',
        hasDropdown: reportsEnabled && freshVisualsEnabled,
        hasAccess: reportsEnabled || freshVisualsEnabled,
        dropdownChoices: [{
          label: 'fs.shortcuts.goto_tab.reports',
          link: '/itil/reports',
          icon: 'standard-reports'
        }, {
          label: 'fs.common.analytics',
          link: '/itil/analytic_reports',
          icon: 'analytics-reports'
        }]
      },
      {
        label: this.intl.t('fs.admin'),
        icon: 'settings',
        link: '/admin/home',
        hasAccess: get(this, 'currentUser').hasAbility('view_admin') || get(this, 'currentUser').hasAbility('manage_canned_responses') || get(this, 'currentUser').hasAbility('manage_scenario_automation_rules')
      }
    ];
  }),

  didRender() {
    this._super(...arguments);

    let dropdownEls = document.querySelectorAll('.nav-primary .ember-basic-dropdown-trigger');
    [].forEach.call(dropdownEls, (el) => el.removeAttribute('aria-owns'));
  },

  didInsertElement() {
    this._super(...arguments);
  },
  willDestroyElement() {
    this._super(...arguments);
  },

  init() {
    this._super(...arguments);
  },

  actions: {
    goToDashboard() {
      get(this, 'router').transitionTo('/');
    },
    goToTickets() {
      get(this, 'router').transitionTo('helpdesk.tickets');
    },
    goToContacts() {
      get(this, 'router').transitionTo('helpdesk.contacts');
    },
    goToSolutions() {
      this._clickOnIframeLink('solutions');
    },
    goToForums() {
      this._clickOnIframeLink('forums');
    },
    goToReports() {
      this._clickOnIframeLink('reports');
    },
    goToAdmin() {
      // to prevent shortcuts from printing on autofocus field
      run.next(() => {
        get(this, 'router').transitionTo('helpdesk.admin');
      });
    },
    focusSubMenuLink(selector) {
      run.later(() => {
        let focusEl = document.querySelector(selector);
        if (focusEl) {
          focusEl.focus();
        }
      }, 3);
    },
    KeyFocusSubmenuLink(selector, dropdown, event) {
      if ([keyStrokes.ENTER, keyStrokes.TAB].includes(event.keyCode)) {
        this.send('focusSubMenuLink', selector);
      }
    },
    oniFrameLinkClicked(link) {
      let previousLink = get(this, 'router.location.history.state.path');
      if (previousLink.startsWith(link)) {
        let [iframe] = document.getElementsByClassName('iframe-content');
        iframe.src += '';
      }
    }
  },

  _clickOnIframeLink(path) {
    let anchor = document.querySelector(`a[href='/a/${path}/']`);
    if (anchor) {
      anchor.click();
    }
  },

  calculatePosition(trigger, content) {
    let { top, left, width, height } = trigger.getBoundingClientRect();
    let { height: contentHeight } = content.getBoundingClientRect();
    let style = {
      left: left + width,
      top: top + window.pageYOffset + (height / 2) - (contentHeight / 2)
    };
    return { style };
  }

});
