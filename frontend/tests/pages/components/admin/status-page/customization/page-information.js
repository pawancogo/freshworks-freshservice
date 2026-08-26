import {
	collection,
	create,
	property
} from "ember-cli-page-object";
import { triggerEvent } from '@ember/test-helpers';

import AccordionInForm from 'freshservice/tests/pages/components/ui-components/accordion-in-form';
import inputField, { fileField } from 'freshservice/tests/pages/components/ui-components/form-field';
import linkFieldObject from 'freshservice/tests/pages/components/ui-components/link-field';
import addLinks from 'freshservice/tests/pages/components/app-components/add-links';
import switchWithDescription from 'freshservice/tests/pages/components/ui-components/switch-with-description';

const accordion = { ...AccordionInForm };
delete accordion.scope;

export default create({
	form: {
		scope: '[data-test-field-name="status-page-page-information-form"]',
		accordions: collection('.render-component .accordion-in-form', accordion),
		statusPageTitle: {
			scope: '[data-test-field-name="name"]',
			...inputField
		},
		statusPageDomain: {
			scope: '[data-test-field-name="domain"]',
			...inputField
		},
		descriptionBtn: {
			scope: '.toggle-reveal-btn'
		},
		statusPageDescription: {
			scope: '[data-test-field-name="settings.description"]',
			...inputField
		},
		supportUrl: {
			scope: '[data-test-field-name="settings.support.portal_url"]',
			...inputField
		},
		reportAProblemUrl: {
			scope: '[data-test-field-name="settings.support.report_problem_url"]',
			...inputField
		},
		headerLink: {
			...linkFieldObject,
			scope: '.customization-header-links'
		},
		footerLinks: {
			...addLinks,
			scope: '.footers-field'
		},
		copyright: {
			scope: '[data-test-field-name="settings.copyright_disclaimer"]',
			...inputField
		},
		homepageUrl: {
			scope: '[data-test-field-name="settings.home_page_url"]',
			...inputField
		},
		customDomainRadioOption: {
			scope: ':nth-of-type(2)[data-test-field-name="isCustomDomain"]',
			...inputField
		},
		customDomains: collection('[data-test-field-name="customDomain"]', {
			...inputField
		}),
		socialLinks: {
			...addLinks,
			scope: '.social_links-field',
		},
		showPageTitle: {
			...switchWithDescription,
			scope: '[data-test-id="settings.show_title"]'
		},
		rss: {
			...switchWithDescription,
			scope: '[data-test-id="settings.show_rss"]'
		},
		favicon: {
			...fileField,
			scope: '[data-test-field-name="favicon"]'
		},
		logo: {
			...fileField,
			scope: '[data-test-field-name=logo"]'
		},
		async addAttachment(fileObject, attachment = 'favicon') {
			await triggerEvent(`[data-test-field-name="${attachment}"] input.input-file-upload`,
				'change', { files: [fileObject] });
		},
		accordion: {
			scope: '.accordion-in-form',
			trigger: {
				scope: '.ui-accordion-header-trigger'
			},
			content: {
				scope: '.ui-accordion-panel-wrapper',
				statusPageName: {
					scope: '[data-test-field-name="name"]',
					input: {
						scope: 'input'
					}
				},
				headerLinks: {
					scope: '.customization-header-links',
					name: {
						scope: '[data-test-field-name="label"] input'
					},
					url: {
						scope: '[data-test-field-name="url"] input'
					}
				}
			}
		}
	},
	supportPhoneNumber: {
		scope: '.fs-phone-number',
		extension: {
			scope: '.ember-basic-dropdown',
			trigger: {
				scope: '.ember-power-select-trigger'
			},
			firstCountryCode: {
				scope: '.ember-power-select-option[data-option-index="0"]'
			},
			selectedItem: {
				scope: '.ember-power-select-selected-item .country-ext'
			},
			clear: {
				scope: '.ember-power-select-clear-btn'
			}
		},
		number: {
			scope: '.ember-text-field'
		},
		error: {
			scope: '.error-text'
		}
	}
});

export const PageInformationFooter = create({
  scope: '#status-page-customization-footer',
  saveButton: {
    scope: '.form-button--submit',
    isDisabled: property('disabled'),
  },
  cancelButton: {
    scope: '.form-button--reset'
  }
});

export const PageInformationConfirmationModals = create({
  scope: '.cancel-confirmation-modal',
  cancelModal: { scope: '[data-test-id="modal-cancel"]' },
  discardChanges: { scope: '[data-test-id="modal-submit"]' }
});
