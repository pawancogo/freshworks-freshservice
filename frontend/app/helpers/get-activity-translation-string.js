import Helper from '@ember/component/helper';
import { inject as service } from '@ember/service';
import { assert } from '@ember/debug';

import { ACTIVITY_IDENTIFIERS } from 'freshservice/constants/activities';
import { jsonStringify } from 'freshservice/utils/common';

export default class getActivityTranslationString extends Helper {
  @service intl;
  translationKey = ["fs", "activities"];

  // if params 'variables' is of a common structure use this.generateContent on activity-type constant file, else use it inside specific action-identifier with required 'variables' as params
  // TODO: refactor based on FS-84061
  generateContent(variables) {
    if(!this.isError) {
      let translationKey = this.translationKey.join(".");

      return this.intl.t(translationKey, variables);
    }
  }

  onErrorParsing(err) {

    // !IMPORTANT : Using try catch, we need this to find errors since we are constucting keys dynamically

    assert(`Error parsing activity ${this.payloadId}\n${err}`);
  }

  generateNotablePath(url, hasURL, title) {
    return hasURL ? `<a href="${url}" data-pjax="#body-container">${title}</a>` : `<b>${title}</b>`;
  }

  generateNotablePathForEmber(url, transitionOption, hasURL, title) {
    let option = jsonStringify(transitionOption);

    return hasURL ? `<a href="${url}" data-ember-transition=${option} >${title}</a>` : `<b>${title}</b>`;
  }

  checkIfTaskAction(action) {
    return (action.type?.indexOf("task") === 0);
  }

  userActionTranslator(payloadActionType) {
    ACTIVITY_IDENTIFIERS.userAction.bind(this)(payloadActionType);
  }

  taskActionTranslator(action) {
    const title = `${action.content.task_name} (#${action.content.task_id})`;

    this.itilCommentPath = this.conditionalTransition(`${this.actionURL}?current_tab=tasks`, `${this.actionURL}#tasks`, title, {current_tab: 'tasks'});

    this.translationKey.pop();
    this.translationKey.push("task");

    ACTIVITY_IDENTIFIERS.taskAction.bind(this)(action.type, action.content);
  }

  propertyUpdateActionTranslator(action) {
    const propUpdated = Object.keys(action.content)[0];

    ACTIVITY_IDENTIFIERS.propUpdateAction.bind(this)(propUpdated, action.content);
  }

  ticketTimesheetActionTranslator(timesheet) {
    this.itilCommentPath = this.conditionalTransition(`${this.actionURL}?current_tab=timesheets`, `${this.actionURL}#timesheets`,
      'Timesheet', {current_tab: 'timesheets'});

    this.translationKey.push('timesheet');

    ACTIVITY_IDENTIFIERS.ticketTimesheetAction.bind(this)(timesheet);
  }

  ticketConvoActionTranslator(action) {
    this.toEmails = action.content.note.to_emails;
    this.translationKey.push("conversation");
    const id = action.content.note.id;
    const generateUrl = title =>
      this.conditionalTransition(`${this.actionURL}?focus_conversation=${id}`, `${this.actionURL}#notes${id}`, title, {focus_conversation: id});

    ACTIVITY_IDENTIFIERS.ticketConvoAction.bind(this)(action.content.note, generateUrl);
  }

  ticketActionTranslator(action) {
    // when using this.generateContent inside specific translator function use 'return' here
    return ACTIVITY_IDENTIFIERS.ticketAction.bind(this)(action.type, action);
  }

  announcementActionTranslator(action) {
    ACTIVITY_IDENTIFIERS.announcementAction.bind(this)(action);
  }

  pcrActionTranslator(action) {
    ACTIVITY_IDENTIFIERS.pcrAction.bind(this)(action);
  }

  ciActionTranslator(action) {
    ACTIVITY_IDENTIFIERS.ciAction.bind(this)(action);
  }

  contractActionTranslator(action) {
    ACTIVITY_IDENTIFIERS.contractAction.bind(this)(action);
  }

  projectActionTranslator(action) {
    return ACTIVITY_IDENTIFIERS.projectAction.bind(this)(action);
  }

  itTaskActionTranslator(action) {
    return ACTIVITY_IDENTIFIERS.itTaskAction.bind(this)(action);
  }

  linkCommentTypeIdentifier(commentType, url) {
    let linkText = this.intl.t(`fs.modules.${commentType.toLowerCase()}`);

    this.translationKey.push(`linked_to_${commentType.toLowerCase()}`);

    return this.conditionalTransition(`${url}?current_tab=associations`, `${url}#associations`, linkText, {current_tab: 'associations'});

  }

  detachCommentTypeIdentifier(commentType, url) {
    let linkText = this.intl.t(`fs.modules.${commentType.toLowerCase()}`);

    this.translationKey.push(`detached_from_${commentType.toLowerCase()}`);

    return this.conditionalTransition(`${url}?current_tab=associations`, `${url}#associations`, linkText, {current_tab: 'associations'});
  }

  conditionalTransition(emberUrl, oldUrl, linkText, queryParams) {
    const transitionOption = {
      name: this.emberActionRoute,
      models: this.activeId,
      options: { queryParams }
    };

    return this.emberActionRoute && this.isEmberDetailEnabled
      ? this.generateNotablePathForEmber(emberUrl, transitionOption, this.activeId, linkText)
      : this.generateNotablePath(oldUrl, this.activeId, linkText);
  }

  compute(params) {
		this.translationKey = ["fs", "activities"];
    const [payload, enabledFeatures] = params;
    this.payloadId = payload.id;
    this.enabledFeatures = enabledFeatures;

    return ACTIVITY_IDENTIFIERS.activityType.call(this, payload);
  }
}
