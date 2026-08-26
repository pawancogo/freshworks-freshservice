import { attribute, clickable, create, isVisible, text } from 'ember-cli-page-object';
import { getter } from 'ember-cli-page-object/macros';

const taskHeading = '[data-test-id="task-heading"]';
const taskTitleLabel = '[data-test-id="task-title-label"]';
const taskTitleValue = '[data-test-id="task-title-value"]';
const taskDescriptionLabel = '[data-test-id="task-description-label"]';
const taskDescriptionValue = '[data-test-id="task-description-value"]';
const markCompleteBtn = '[data-test-id="mark-complete-btn"]';

export default create({
  taskHeading: text(taskHeading),
  isTaskHeadingVisible: isVisible(taskHeading),
  isTaskTitleLabelVisible: isVisible(taskTitleLabel),
  taskTitleValue: text(taskTitleValue),
  isTaskDescriptionLabelVisible: isVisible(taskDescriptionLabel),
  taskDescriptionValue: {
    scope: taskDescriptionValue,
    content: getter(function () {
      return document.querySelector(this.scope)?.innerHTML.trim();
    })
  },
  isMarkCompleteBtnVisible: isVisible(markCompleteBtn),
  isMarkCompleteBtnDisabled: attribute('disabled', markCompleteBtn),
  clickMarkCompleteBtn: clickable(markCompleteBtn)
});
