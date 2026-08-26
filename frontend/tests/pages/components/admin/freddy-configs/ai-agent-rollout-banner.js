import {
  create, isVisible, clickable, text
} from 'ember-cli-page-object';

const SELECTORS = {
  'AI_ROLLOUT_BANNER': '.ai-rollout-banner',
  'BANNER_TEXT': '.ai-banner-text',
  'LAUNCH_BUTTON': 'button.btn-secondary',
  'CONFIRMATION_MODAL': '.ai-agent-rollout-banner-modal',
  // Try multiple selector patterns for modal buttons
  'MODAL_SUBMIT_BUTTON': '.ai-agent-rollout-banner-modal [data-test-id="modal-submit"], .ai-agent-rollout-banner-modal .btn-primary, .ai-agent-rollout-banner-modal .modal-footer button:first-child',
  'MODAL_CANCEL_BUTTON': '.ai-agent-rollout-banner-modal [data-test-id="modal-cancel"], .ai-agent-rollout-banner-modal .btn-default, .ai-agent-rollout-banner-modal .modal-footer button:last-child'
};

export default create({
  banner: {
    scope: SELECTORS.AI_ROLLOUT_BANNER,
    isVisible: isVisible(),
    
    text: {
      scope: SELECTORS.BANNER_TEXT,
      isVisible: isVisible(),
      content: text()
    },
    
    launchButton: {
      scope: SELECTORS.LAUNCH_BUTTON,
      isVisible: isVisible(),
      click: clickable()
    }
  },
  
  modal: {
    scope: SELECTORS.CONFIRMATION_MODAL,
    isVisible: isVisible(),
    
    submitButton: {
      scope: SELECTORS.MODAL_SUBMIT_BUTTON,
      isVisible: isVisible(),
      click: clickable()
    },
    
    cancelButton: {
      scope: SELECTORS.MODAL_CANCEL_BUTTON,
      isVisible: isVisible(),
      click: clickable()
    }
  },
  
  // Helper methods
  async openModal() {
    await this.banner.launchButton.click();
    // Wait a bit for modal to render
    await new Promise(resolve => setTimeout(resolve, 100));
  },
  
  async confirmLaunch() {
    // Ensure modal is visible before trying to click
    if (!this.modal.isVisible) {
      throw new Error('Modal is not visible, cannot confirm launch');
    }
    await this.modal.submitButton.click();
  },
  
  async cancelLaunch() {
    // Ensure modal is visible before trying to click
    if (!this.modal.isVisible) {
      throw new Error('Modal is not visible, cannot cancel launch');
    }
    await this.modal.cancelButton.click();
  }
});
