import { create, text } from 'ember-cli-page-object';

export default create({
    postIncidentReportContainer: {
        scope: '[data-test-id="post-incident-report-section"]'
    },
    postIncidentReportIcon: {
        scope: '[data-test-icon="post-incident-report-icon"]'
    },   
    postIncidentReportTitle: {
        scope: '[data-test-title="post-incident-report-title"]'
    },
    createReportButton: {
        scope: '[data-test-button="create-report-button"]'
    },
    reportId: {
        scope: '[data-test-id="report-id"]'
    },
    reportState: {
        scope: '[data-test-id="report-state"]'
    },
    approvalActions: {
        scope: '[data-test-id="approval-actions-container"]',
        approveBtn: {
            scope: '[data-test-id="approval-approve-btn"]'
        },
        rejectBtn: {
            scope: '[data-test-id="approval-reject-btn"]'
        }
    },
    approvalStatus: {
        scope: '[data-test-id="report-state"]'
    },
    notification: {
        refreshButton: {
            scope: '[data-test-id="refresh-notification"]',
        },
        refreshButtonLabel: text(
            '.notification-with-close-wrapper .notification-label'
        ),
        closeButton: {
            scope: '.notification-with-close-wrapper .refresh-notification-close',
        },
    },
});