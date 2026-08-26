import { create, isVisible, text, collection } from 'ember-cli-page-object';

const approvalEntity = '[data-test-id="approval-entity"]';
const approvalEntityLoading = '[data-test-id="approval-entity-loading"]';
const approvalEntityError = '[data-test-id="approval-entity-error"]';
const approvalEntityEmpty = '[data-test-id="approval-entity-empty"]';
const approvalEntityHeaderTitle = '.approval-entity-header-title';
const approvalEntityHeaderSubtext = '.approval-entity-header-subtext';
const approvalGroupAccordion = '.approval-group-accordion';

export default create({
  scope: approvalEntity,
  isVisible: isVisible(approvalEntity),
  isLoadingVisible: isVisible(approvalEntityLoading),
  isErrorVisible: isVisible(approvalEntityError),
  isEmptyVisible: isVisible(approvalEntityEmpty),
  headerTitle: text(approvalEntityHeaderTitle),
  headerSubtext: text(approvalEntityHeaderSubtext),
  errorText: text(approvalEntityError),
  emptyText: text(approvalEntityEmpty),
  approvalGroups: collection(approvalGroupAccordion)
});
