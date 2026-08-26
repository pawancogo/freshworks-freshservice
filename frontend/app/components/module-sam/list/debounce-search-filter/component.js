import Component from '@ember/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { task, timeout } from 'ember-concurrency';

const DEBOUNSE_MS = 350;

export default class DebounceSearchFilterComponent extends Component {
  tagName = '';
  @tracked value = '';

  @(task(function*(searchText = '') {
    let trimmedSearchText = searchText.trim();
    let searchTextLength = trimmedSearchText.length;

    this.value = searchText;

    this.toggleSidebar(searchTextLength < 1);
    yield timeout(DEBOUNSE_MS);

    if(searchTextLength !== 1) {
      this.triggerSearch(trimmedSearchText);
    }
  }).restartable())
  search;

  @action
  clearSearch(e) {
    if (e) {
      e.preventDefault();
      e.stopPropagation();
    }
    this.value = '';
    const searchInput = document.getElementById('sam-searchbox');
    if (searchInput) {
      searchInput.value = '';
    }
    this.toggleSidebar(true);
    this.triggerSearch('');
  }
}
