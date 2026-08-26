import Component from '@glimmer/component';
import { inject as service } from "@ember/service";
import { task, timeout } from 'ember-concurrency';
import { isBlank } from '@ember/utils';
import { loc } from "@ember/string";
import { action } from "@ember/object";
import { isEmpty } from '@ember/utils';
import { SEARCH_CONSTANTS, EMAIL_REGEX, EMAILS_LIMIT } from "freshservice/constants/tickets/conversation";
import { appendAutoCompleteQueryParams } from 'freshservice/utils/workspace';

export default class ModuleTicketsDetailsConversationActionsEditorFieldComponent extends Component {

  @service fetch;
  @service currentAccount;

  // includeAgents is applicable only for MSP mode
  requesterSearchUrl = appendAutoCompleteQueryParams({
    basePath: SEARCH_CONSTANTS.SEARCH_REQUESTER_URL,
    workspaceId: this.args.ticketModel?.workspaceId,
    currentAccount: this.currentAccount,
    includeAgents: true
  });

  get fieldLabel() {
    if(this.args.fieldType === "to")
      return `fs.tickets.conversations.${this.args.label}`;
    else 
      return `fs.tickets.conversations.${this.args.fieldType}`;
  }

  get isModernPage() {
    return window.mode === 'modern-ui';
  }

  get noteEditorToField() {
    return this.args.fieldType === "to" && this.args.editorType === "note";
  } 

  get hostUrl() {
    return this.fetch.host;
  }
  get emailsLimit() {
    return EMAILS_LIMIT;
  }
  get setFromExternalAction() {
    return this.args.setFromExternalAction;
  }

  get fieldOptions() {
    return {
      'allowExternalAction': this.setFromExternalAction,
      allowCreateOnBlur: true,
      allowCommaSeparatedValues: true,
      beforeOptionsComponent: 'module-tickets/details/conversation-actions/editor-field/before-options'
    };
  }

  @(task(function* (term) {
    if (isBlank(term) || term.length < SEARCH_CONSTANTS.MIN_SEARCH_LENGTH) {
      return [];
    }

    yield timeout(SEARCH_CONSTANTS.SEARCH_DEBOUNCE_MS);

    let results = [];
    let searchURL = loc(SEARCH_CONSTANTS.SEARCH_AGENT_URL,term);

    let response = yield this.fetch.request(searchURL, SEARCH_CONSTANTS.SEARCH_REQUEST_OPTIONS);

    results = response.results.map((result) => {
      return `${result.value} <${result.id}>`
    });

    // removing selected email values from search result
    let selectedFieldOptions = this.args.selectedOptions || [];
		results = results.filter(result => !selectedFieldOptions.includes(result));
                      
    return results;
  }).restartable()) searchOptions;

  @action 
  onUpdateEmail(nodelObj, fieldName, fieldValues) {
    if (!isEmpty(fieldValues)) {
      let currentSelection = fieldValues[fieldValues.length - 1];
      let currentValue = currentSelection.details;
      let isValidEmail = EMAIL_REGEX.test(currentValue);
      currentSelection["isValid"] = isValidEmail;
      
      if (currentSelection && !currentSelection['email']) {
        fieldValues[fieldValues.length - 1]['email'] = currentValue;
      }
    }
    this.args.onFieldChange(fieldValues);
  }

}
