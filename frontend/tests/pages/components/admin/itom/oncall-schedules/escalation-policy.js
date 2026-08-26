import { clickable, create, isVisible, count, text, collection, hasClass } from 'ember-cli-page-object';
import { dragSortList } from 'freshservice/tests/pages/components/drag-sort-list';

export default create({
  createButton: isVisible('[data-test-id="create-ep"]'),
  detailCard: count('[data-test-card="ep-details"]'),
  reorderIcon: clickable('[data-test-id="reorder-btn"]'),
  toggleButton: clickable('[data-test-id="ep-status-toggle"]'),
  moreActionBtn: clickable('[data-test-id="more-action-btn"]'),
  clickDeleteEpBtn: clickable('[data-test-btn="ep-delete"]'),
  isDeleteEpBtnVisible: text('[data-test-btn="ep-delete"]'),
  navigateToNext: clickable('[data-test-id=next-btn]'),
  navigateToPrev: clickable('[data-test-id=previous-btn]'),
  pageInfo: text('.page-nav-text'),
  dltConfirmModal: text('.delete-policy-confirmation-modal .title'),
  dltConfirmBtn: clickable('[data-test-id="modal-submit"]'),
  reordering: {
    list: collection('.escalation-policies-list .dragSortItem', {
      text: text('.escalation-policy-name')
    }),
    lib: { ...dragSortList({}, '.handle'), scope: '.dragSortList' },
    listCount: count('.escalation-policies-list .dragSortItem'),
  },
  createButtonDisabled: hasClass('disabled', '[data-test-id="create-ep"]'),
  deleteOptionDisabled: hasClass('disabled', '[data-test-btn="ep-delete"]')
})