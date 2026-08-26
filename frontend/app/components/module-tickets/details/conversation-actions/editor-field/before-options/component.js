import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action, set } from '@ember/object';

export default class EditorFieldBeforeOptionsComponent extends Component {
  @service intl;
  @tracked domainFilters = [];
  searchText = '';
  allText = this.intl.t('fs.common.all');

  get emailList() {
    const domains = [];

    if (this.args.select.loading || (this.searchText === this.args.select.searchText)) {
      //  Not updating email list when loading or when search text has not changed
      return this.args.select._rawSearchResults;
    }
    this.searchText = this.args.select.searchText;

    if (this.args.select?.results?.length) {
      this.args.select._rawSearchResults.forEach(searchResult => {
        const email = this.getEmailValue(searchResult);
        if (email) {
          const domain = this.extractEmailDomainFromSearch(email);
          if (domain) {
            domains.push(domain);
          }
        }
      });
    }
    //  Remove duplicates in domains
    const uniqueDomains = [...new Set(domains)];
    const filters = uniqueDomains.map((d) => ({ isSelected: false, name: d }));
    if (filters.length) {
      //  The "All" filter added
      filters.unshift({ isSelected: true, name: this.allText });
      this.domainFilters = filters;
    } else {
      this.domainFilters = [];
    }

    //  _rawSearchResults contains the raw results from the search without filtering
    return this.args.select._rawSearchResults;
  }

  applyFilter() {
    const selectedDomains = this.domainFilters.filter(f => f.isSelected).map(a => a.name),
      list = this.emailList,
      filteredList = [];
    if (!selectedDomains.length) {
      //  If no domain is selected, set to "All"
      this.domainClicked(this.allText);
      return;
    }
    list.forEach((e) => {
      const email = this.getEmailValue(e);
      if (email) {
        const emailDomain = this.extractEmailDomainFromSearch(email);
        if (emailDomain && selectedDomains.includes(emailDomain)) {
          filteredList.push(e);
        }
      }
    });

    set(this, 'args.select.results', filteredList);
  }

  resetFilter() {
    const list = this.emailList;
    set(this, 'args.select.results', list);
  }

  @action
  domainClicked(domainName) {
    if (domainName === this.allText) {
      const updatedDomainFilters = this.domainFilters.map(f => ({ isSelected: f.name === domainName, name: f.name }));
      this.domainFilters = [...updatedDomainFilters];
      this.resetFilter();
    } else {
      //  Other than "All"
      const updatedDomainFilters = this.domainFilters.map(f => {
        if (f.name === this.allText) {
          //  set "All" as false
          return { isSelected: false, name: f.name }
        } else {
          //  current click - unselect if selected or select if not selected
          //  others - keep selection
          return { isSelected: f.name === domainName ? !f.isSelected : f.isSelected, name: f.name }
        }
      });
      this.domainFilters = [...updatedDomainFilters];
      this.applyFilter();
    }
  }

  getEmailValue(searchResult) {
    //  For Note, search result is string, otherwise it is an object with a key email
    return this.args.isNote ? searchResult : searchResult?.email;
  }

  extractEmailDomainFromSearch(emailString) {
    if (this.args.isNote) {
      //  get "sample@freshservice.com" from "Sample <sample@freshservice.com>"
      const allMatches = emailString.match(new RegExp('<' + "(.*)" + '>'));
      emailString = allMatches.length ? allMatches[allMatches.length - 1] : ''; //  get last item among substrings that come in between '<' and '>'
    }
    //  get "freshservice.com" from "johndoe@freshservice.com"
    return emailString ? emailString.split('@').pop() : '';
  }

}
