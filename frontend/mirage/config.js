import bootstrap from 'freshservice/mirage/fixtures/bootstrap';
import user from 'freshservice/mirage/fixtures/user';
import agentsGroups from 'freshservice/mirage/fixtures/agents_groups';
import associatedCisHandler from './endpoints/associated-cis';

// TODO: Can be aggregated into a single file and import that single file here
import searchRoutes from './endpoints/search';
import ticketRoutes from './endpoints/ticket';
import ticketFormFieldsRoutes, { workspaceTicketFormFieldsRoutes } from './endpoints/ticket-form-fields';
import departments from './endpoints/departments';
import departmentsFields from './endpoints/department_fields';
import requesterFields from './endpoints/requester-fields';
import userRoutes from './endpoints/user';
import samRoutes from './endpoints/sam';
import amsRoutes from './endpoints/ams';
import itomAmsRoutes from './endpoints/itom-ams';
import itomServicesRoutes from "./endpoints/services";
import itamAutocompleteRoutes from './endpoints/itam-autocomplete';
import scheduleRoutes from './endpoints/schedule';
import solutionRoutes from './endpoints/solutions';
import assetRoutes from './endpoints/assets';
import taskRoutes from './endpoints/task';
import approvalRoutes from './endpoints/approvals';
import boardRoutes from './endpoints/board';
import conversationsRoutes from './endpoints/conversations';
import cannedResponseRoutes from "./endpoints/canned-response";
import ticketTemplates from './endpoints/ticket-templates';
import rtsRoutes from './endpoints/rts';
import emailConfigRoutes from './endpoints/email_configs';
import requesterRoutes from './endpoints/requester';
import tabRoutes from './endpoints/tabs';
import integrationRoutes from './endpoints/integrations';
import ticketFreshdeskRoutes from './endpoints/ticket-freshdesk';
import ticketFreshdeskConversationRoutes from './endpoints/ticket-freshdesk-conversation';
import businessRulesRoutes from './endpoints/business-rules';
import nativeIntegrationRoutes from './endpoints/native_integrations';
import workspaceRoutes from './endpoints/workspace';
import announcementRoutes from './endpoints/announcement';
import groupRoutes from './endpoints/group';
import timeEntries from './endpoints/time-entries';
import planningFieldsRoutes from './endpoints/planning-fields';
import changeRoutes from './endpoints/change';
import clientsRoutes from './endpoints/clients';
import changeTemplates from './endpoints/change-templates';
import releaseRoutes from './endpoints/release';
import problemRoutes from './endpoints/problem';
import projectTasksRoutes from './endpoints/project_task';
import workloadRoutes from './endpoints/workload';
import serviceRequestRoutes from './endpoints/service_request';
import subscriberRoutes from './endpoints/subscriber';
import subscriberGroupRoutes from './endpoints/subscriber-group';
import formFieldsRoutes from './endpoints/form-fields';
import languageRoutes from './endpoints/language';
import locations from './endpoints/locations';
import freshreleaseRoutes from './endpoints/freshrelease';
import businessObjects from "./endpoints/business-objects";
import { translationsData } from 'freshservice/mirage/constants/translations';
import purchaseOrderRoutes from './endpoints/purchase-orders';
import poVendorRoutes from './endpoints/po-vendors';
import fulfillmentRoutes from './endpoints/fulfillment';
import currencyRoutes from './endpoints/currencies';
import statusPageRoutes from './endpoints/status-page';
import postIncidentRoutes from './endpoints/post-incident-report';
import postIncidentReportTemplateRoutes from './endpoints/post-incident-report-template';
import notePageRoutes from './endpoints/notes';
import knowledgeInsightsRoutes from './endpoints/knowledge-insights';
import dashboardRoutes from './endpoints/dashboards';
import msTeamCollaborationRoutes from './endpoints/ms-team-collaboration';
import agentRoutes from './endpoints/agents';
import activitiesPageRoutes from './endpoints/activities';
import feedbackRoutes from './endpoints/feedbacks';
import freddyConfigsRoutes from './endpoints/freddy-configs';
import documentTemplateRoutes from './endpoints/document-templates';
import portalVersionRoutes from './endpoints/portal-version';
import uploadImage from './endpoints/inline_images';
import roleRoutes from './endpoints/roles';
import sharerRoutes from './endpoints/sharer';
import devopsRoutes from './endpoints/devops';
import federatedSharepointRoutes from './endpoints/sharepoint';
import genAiRoutes from './endpoints/gen-ai';
import maintenanceWindowsRoutes from './endpoints/maintenance-window';
import configSetsRoutes from './endpoints/instance-management/config-sets';
import clonedInstancesRoutes from './endpoints/instance-management/cloned-instances';
import sandboxSyncHistoryRoutes from './endpoints/instance-management/sync-history';
import instanceConfigurationsRoutes from './endpoints/instance-management/instance-configurations';
import authenticationRoutes from './endpoints/freshid/authentication';
import orgAdminRoutes from './endpoints/freshid/org-admin';
import onbOfbActivityCenterRoutes from './endpoints/onb-ofb-activity-center';
import accountModeRoutes from './endpoints/account-mode';
import msteamsRoutes from './endpoints/servicebot/msteams';
import slackRoutes from './endpoints/servicebot/slack';
import dayPassRoutes from './endpoints/day-pass';
import tfsRoutes from './endpoints/tfs';
import storySampleApis from './endpoints/story-sample-apis';
import journeyRoutes from './endpoints/journey';
import journeyRequestsRoutes from './endpoints/journey-requests';
import userFeedback from './endpoints/user-feedback';
import portalRoutes from './endpoints/portals';
import zoomCollaborationRoutes from './endpoints/zoom-collaboration';
import assignmentPoliciesRoutes from './endpoints/assignment-policies';
import trsMetricsRoutes from './endpoints/trs-metrics';
import expressionEvaluationRoutes from './endpoints/expression-evaluation';
import checklistRoutes from './endpoints/checklist';

export default function () {
	this.logging = true;

	this.passthrough('http://localhost.freshservice-dev.com:4200/a/**');
	this.passthrough('http://localhost.freshservice-dev.com:4000/**');
	this.passthrough('http://localhost.freshservice-dev.com:7357/**');
	this.passthrough('https://rts-staging.freshworksapi.com/v2/**');
	this.passthrough('https://widget.freshworks.com/**');

	this.passthrough(request => request.url.includes('skipMirage')); // For storybook to load translations from server we are setting skipMirage in the url query param

	this.get('/api/_/bootstrap/account', () => { bootstrap });
	this.get('/api/_/bootstrap/me', () => { user });
	this.get('/api/_/bootstrap/agents_groups', () => agentsGroups);
	this.get('/a/translations/en.json', () => translationsData, 200);

	// All mocked end points
	searchRoutes(this);
	ticketFormFieldsRoutes(this);
	workspaceTicketFormFieldsRoutes(this);
	departments(this);
	departmentsFields(this);
	requesterFields(this);
	ticketRoutes(this);
	msTeamCollaborationRoutes(this);
	userRoutes(this);
	samRoutes(this);
	amsRoutes(this);
	itomAmsRoutes(this);
	itomServicesRoutes(this);
	itamAutocompleteRoutes(this);
	solutionRoutes(this);
	taskRoutes(this);
	scheduleRoutes(this);
	assetRoutes(this);
	fulfillmentRoutes(this);
	emailConfigRoutes(this);
	requesterRoutes(this);
	tabRoutes(this);
	approvalRoutes(this);
	boardRoutes(this);
	conversationsRoutes(this);
	cannedResponseRoutes(this);
	ticketTemplates(this);
	rtsRoutes(this);
	serviceRequestRoutes(this);
	integrationRoutes(this);
	ticketFreshdeskRoutes(this);
	ticketFreshdeskConversationRoutes(this);
	businessRulesRoutes(this);
	timeEntries(this);
	planningFieldsRoutes(this);
	nativeIntegrationRoutes(this);
	workspaceRoutes(this);
	clientsRoutes(this);
	announcementRoutes(this);
	groupRoutes(this);
	workloadRoutes(this);
	changeRoutes(this);
	changeTemplates(this);
	problemRoutes(this);
	releaseRoutes(this);
	projectTasksRoutes(this);
	formFieldsRoutes(this);
	languageRoutes(this);
	freshreleaseRoutes(this);
	locations(this);
	businessObjects(this);
	purchaseOrderRoutes(this);
	subscriberRoutes(this);
	subscriberGroupRoutes(this);
	poVendorRoutes(this);
	currencyRoutes(this);
	statusPageRoutes(this);
	postIncidentRoutes(this);
	notePageRoutes(this);
	knowledgeInsightsRoutes(this);
	dashboardRoutes(this);
	agentRoutes(this);
	portalVersionRoutes(this);
	activitiesPageRoutes(this);
	freddyConfigsRoutes(this);
	documentTemplateRoutes(this);
	feedbackRoutes(this);
	uploadImage(this);
	roleRoutes(this);
	sharerRoutes(this);
	devopsRoutes(this);
	federatedSharepointRoutes(this);
	genAiRoutes(this);
	maintenanceWindowsRoutes(this);
	configSetsRoutes(this);
	clonedInstancesRoutes(this);
	sandboxSyncHistoryRoutes(this);
	instanceConfigurationsRoutes(this);
	authenticationRoutes(this);
	orgAdminRoutes(this);
	onbOfbActivityCenterRoutes(this);
	accountModeRoutes(this);
	msteamsRoutes(this);
	slackRoutes(this);
	dayPassRoutes(this);
	tfsRoutes(this);
	storySampleApis(this);
	postIncidentReportTemplateRoutes(this);
	journeyRoutes(this);
	journeyRequestsRoutes(this);
	userFeedback(this);
	portalRoutes(this);
	zoomCollaborationRoutes(this);
	assignmentPoliciesRoutes(this);
	trsMetricsRoutes(this);
	expressionEvaluationRoutes(this);
	checklistRoutes(this);

	// Mock associated CIs for ticket and change print tests
	this.get('/api/_/tickets/:id/associated-cis', associatedCisHandler);
	this.get('/api/_/changes/:id/associated-cis', associatedCisHandler);

	this.post('/api/_/attachments', (schema, request) => {
		// For Attachment model to be updated, the attachment should be created as `new File()`
		// If Attachment model should be ignored, the attachment should be created as `new Blob()`
		let attachmentData = JSON.parse(request.requestBody);
		if(attachmentData.content_file_name !== undefined) {
			attachmentData.attachment_url = '/attachment';
			let newAttachment = schema.attachments.create(attachmentData);
			return newAttachment.toJSON();
		} else {
			return schema.attachments.create(attachmentData);
		}
	});

	this.delete('/api/_/attachments/:id', (schema, request) => {
		const attachment = schema.attachments.find(request.params.id);
		attachment.destroy();
		return new Response(204, {}, {});
	});

	this.put('/api/_/attachments/:id', () => {
		return new Response(204, {}, {});
	});

	this.delete('/api/_/itil_attachments/:id', (schema, request) => {
		const attachment = schema.itilAttachments.find(request.params.id);
		attachment.destroy();
		return new Response(204, {}, {});
	});

	this.get('/api/_/bootstrap/version', () => {
		return new Response(200, {}, {});
	});

	this.passthrough();
}
