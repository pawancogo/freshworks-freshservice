import { create, attribute } from 'ember-cli-page-object';
import RelatedIncidents from 'freshservice/tests/pages/components/module-tickets/post-incident-report/related-incidents';
import FeedbackModalForm from 'freshservice/tests/pages/components/app-components/feedback-modal-form/feedback';
import FreddyBanner from 'freshservice/tests/pages/components/module-tickets/post-incident-report/form/freddy-banner';

export default create({
	freddyStateContainer: {
		scope: '.freddy-state-container',
		discardBtn: {
			scope: '[data-test-id="discard-content-btn"]',
		},
	},
	header: {
		scope: '.header-banner',
		freddyBanner: FreddyBanner,
		customFroalaToolbar: {
			scope: '.pir-editor-toolbar'
		}
	},
	form: {
		scope: '[data-test-field-name="post-incident-report-form"]',
		subject: {
			scope: '[data-test-field-name="subject"]',
			inputField: {
				scope: 'input',
			},
			error: {
				scope: '.form-field--errors',
			},
		},
		contentHtml: {
			scope: '[data-test-field-name="contentHtml"]',
			textareaField: {
				scope: '.fr-element',
			},
		},
	},
	cancelPirModal: {
		scope: '.pir-cancel-confirmation-modal',
		cancelModal: {
			scope: '[data-test-id="modal-cancel"]',
		},
		submitModal: {
			scope: '[data-test-id="modal-submit"]',
		},
	},
	postIncidentReportRelatedIncidents: {
		...RelatedIncidents,
	},
	postIncidentReportFooter: {
		scope: '.post-incident-report-footer',
		cancelPostIncidentReport: {
			scope: '[data-test-id="cancel-pir-btn"]',
		},
		savePostIncidentReport: {
			scope: '[data-test-id="save-pir-btn"]',
			disabled: attribute('disabled'),
		},
	},
	freddyPirDiscardConfirmationModal: {
		scope: '.freddy-pir-discard-content-confirmation-modal',
		proceedBtn: {
			scope: '[data-test-id="modal-submit"]',
		},
		cancelBtn: {
			scope: '[data-test-id="modal-cancel"]',
		},
	},
	feedback: {
		...FeedbackModalForm,
	},
});
