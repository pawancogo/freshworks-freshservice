import { clickable, create, isVisible, text, count } from 'ember-cli-page-object';

export default create({
    watchers: count('.entity-watcher'),
    quickActionsWatcherWrapperExists: isVisible('.entity-watcher-wrapper'),
    openWatcherDropdown: clickable('[data-test-id="entity-toggle-watcher"]'),
    watcherDropdownExists: isVisible('.watcher-dropdown'),
    watchersContainerOpened: isVisible('.entity-watchers-container'),
    noWatchersExistenceText: text('.empty-message'),
    watchersListExists: isVisible('.watchers-list'),
    clickOnAddMe: clickable('[data-test-id="entity-watcher-add-me"]'),
    watchingIconHighlightVisible: isVisible('.watching'),
    unwatchWatchers: clickable('[data-test-id="remove-watcher-button-1"]'),
    addWatchersInputExists: isVisible('[data-test-id="entity-watcher-agent-search-dropdown"] .ember-basic-dropdown'),
    dropdownOptionsExists: isVisible('[data-test-id="entity-watcher-agent-search-dropdown"] .ember-power-select-options')
})