import { create, clickable, text, isPresent, collection, attribute } from 'ember-cli-page-object';

export default create({
  scope: '.onboarding-support-email',

  // Modal elements
  isVisible: isPresent(),
  closeButton: clickable('.close-btn'),

  // Global support email section
  globalSection: {
    scope: '.onboarding-support-email-section:first-child',
    title: text('.onboarding-support-email-title'),
    info: text('.onboarding-support-email-info'),
    emailText: text('.onboarding-global-support-email span'),
    copyButton: {
			scope: '.onboarding-global-support-email .btn-link-copy',
			label: attribute('aria-label'),
		},
    editMailboxLink: {
      scope: '.onboarding-mailbox-link:first-child',
      text: text('span'),
      href: attribute('href')
    },
    addMailboxLink: {
      scope: '.onboarding-mailbox-link:last-child',
      text: text('span'),
      href: attribute('href')
    }
  },

  // Client section
  clientSection: {
    scope: '.onboarding-support-email-section:last-child',
    title: text('.onboarding-support-email-title'),
    info: text('.onboarding-support-email-info'),
    hasWorkspaceAutocomplete: isPresent('.onboarding-client-input-container FormFields--AutocompleteControlModel'),
    clientField: {
			scope: '.onboarding-client-input-container [data-test-field-name="client"]',
			dropdown: {
				scope: '.ember-basic-dropdown',
				trigger: {
					scope: '.ember-power-select-trigger'
				},
				input: {
					scope: '.ember-power-select-search-input'
				},
				options: {
					scope: '.ember-power-select-options',
					list: collection('.ember-power-select-option')
				}
			}
		},
    addClientMailboxLink: {
      scope: '.onboarding-client-mailbox-link',
      text: text('span'),
      href: attribute('href')
    }
  },

  // Support email illustration
  hasIllustration: isPresent('img[src="/a/assets/images/onboarding/support-email.svg"]')
});
