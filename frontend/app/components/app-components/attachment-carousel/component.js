import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { TICKET_VIEW, TABLE_SHORTCUTS } from 'freshservice/constants/keyboard-shortcut-trap';
import isKey from 'ember-keyboard/utils/is-key';
const TOOLTIP_DELAY = 300;

export default class AttachmentCarouselComponent extends Component {
  tooltipDelay = TOOLTIP_DELAY;
  keyboardShortcut = {
    esc: TICKET_VIEW.ESCAPE,
    left: TABLE_SHORTCUTS.ARROW_LEFT,
    right: TABLE_SHORTCUTS.ARROW_RIGHT
  };
  @tracked imageLoadedStatusHash = {};
  @tracked currentAttachmentIndex = 0;
  @tracked destinationElement;
  @tracked loadingAttachmentContent = true;
  @tracked animation = 'slideleft';
  @tracked isAnimationRunning = false;
  get currentAttachment() {
    return this.args.attachments[this.currentAttachmentIndex];
  }

  get attachmentUrl() {
    return this.getAttachmentUrl(this.currentAttachment);
  }

  constructor() {
		super(...arguments);

    this.currentAttachmentIndex = this.args.currentAttachmentIndex;
  }

  @action
  getAttachmentUrl(attachment) {
    return attachment.provider ? attachment.attachmentUrl: (attachment.canonicalPath || attachment.attachmentUrl);
  }

  @action
  imageLoaded(attachmentIndex) {
    this.loadingAttachmentContent = false;
    this.updateAnimationStatus(attachmentIndex, true);
    this.imageLoadedStatusHash[attachmentIndex] = true;
  }

  @action
  nextAttachment() {
    if ((this.currentAttachmentIndex + 1) < this.args.attachments.length) {
      this.animation = 'slideleft';
      this.currentAttachmentIndex++;
      this.triggerAnimationOrLoading();
    }
  }
  @action
  previousAttachment() {
    if (this.currentAttachmentIndex !== 0) {
      this.animation = 'slideright';
      this.currentAttachmentIndex--;
      this.triggerAnimationOrLoading();
    }
  }

  @action
  elementInserted() {
    this.destinationElement = document.querySelector('.attachment-carousel-modal')?.closest?.('.ember-modal-overlay');
    if (this.destinationElement) {
      this.destinationElement.addEventListener('keydown', this.keydownHandler);
    }
  }

  @action
  keydownHandler(ev) {
    if (isKey(`keydown:${TICKET_VIEW.ESCAPE}`, ev)) {
      ev.preventDefault();
      ev.stopImmediatePropagation()
      this.args.closeModal();
    }
  }

  @action
  animationEnded(attachmentIndex) {
    this.updateAnimationStatus(attachmentIndex, false);
  }

  @action
  manageFocus(el) {
    document.querySelector(el)?.focus();
  }

  // update if animation need to run or stop.
  updateAnimationStatus(attachmentIndex, running) {
    if (this.currentAttachmentIndex === attachmentIndex) {
      this.isAnimationRunning = running;
    }
  }

  triggerAnimationOrLoading() {
    // if image loaded, trigger animation otherwise trigger loading
    if (this.imageLoadedStatusHash[this.currentAttachmentIndex]) {
      this.isAnimationRunning = true;
    } else {
      this.loadingAttachmentContent = true;
    }
  }

  willDestroy() {
    super.willDestroy(...arguments);
    this.destinationElement.addEventListener('keydown', this.keydownHandler);
  }
}
