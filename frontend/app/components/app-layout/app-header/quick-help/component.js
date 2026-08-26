
// We have excluded this file in production build. Need to revisite this codebase

import Component from '@ember/component';
import {get, set, setProperties} from '@ember/object';

const fs_support_domain = "https://support.freshservice.com", popular_articles = [
  {title : "Getting started with Freshservice", url : "/support/solutions/articles/154123-setting-up-your-support-email-address"},
  {title : "Viewing and accessing information about tickets", url : "/support/solutions/articles/154815-viewing-and-accessing-information-about-tickets"},
  {title : "Replying to tickets", url : "/support/solutions/articles/154906-replying-to-tickets"},
  {title : "Configuring the Service Catalog [Agent Guide]", url : "/support/solutions/articles/199643-configuring-the-service-catalog-agent-guide-"},
  {title : "How to customize the Service Catalog based on User Groups", url : "/support/solutions/articles/200987-how-to-customize-the-service-catalog-based-on-user-groups"},
  {title : "Helping users to your documentation", url : "/support/solutions/articles/156518-helping-users-to-your-documentation"},
  {title : "Controlling the visibility of your solutions and folders", url : "/support/solutions/articles/156540-controlling-the-visibility-of-your-solutions-and-folders"},
  {title : "Password Reset by Self Service", url : "/support/solutions/articles/203933-self-service-password-reset-using-azure-ad"},
  {title : "Extending Freshservice with Integrations", url : "/support/solutions/folders/266547"},
  {title : "Improving IT performance using Freshservice Arcade", url : "/support/solutions/articles/183566-improving-it-performance-using-freshservice-arcade"}
];

const contacts = [{country : "USA & Canada", phone : "+1 866 832-3090"},
                   {country : "UK", phone : "+44 800 808-5790"},
                   {country : "Australia", phone : "+61 894 687-228"}];

export default Component.extend({
  tagName : "",
  isSearched: false,
  articles: popular_articles,
  domain: fs_support_domain,
  term: null,
  loadingSearch: false,
  contacts: contacts,
  suggestDelay: null,

  actions: {
    searchOnEnter(term) {
      if(term.trim().length > 2) {
        clearTimeout(get(this, 'suggestDelay'));
        set(this,'suggestDelay', setTimeout(() => {
          this.send('searchArticles', term);
        }, 500));
      } else {
        this.send('resetSearch');
      }
    },
    resetSearch() {
      setProperties(this, {
        articles: popular_articles,
        isSearched: false,
        term: null
      });
    },
    searchArticles(term) {
      set(this, 'loadingSearch', true);
      fetch(get(this, 'domain') + '/support/search/solutions.json?term=' + term).then((resp) => {
        return resp.json()
      }).then((data) => {
        setProperties(this, {
          articles: data,
          isSearched: true,
          loadingSearch: false,
          term: term
        })
      });
    }
  }
});
