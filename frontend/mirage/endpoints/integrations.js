import { A } from "@ember/array";
const NATIVE_INTEGRATIONS = {
	jira: {
		fetchJiraFields: '/api/_/integrations/jira',
		installedApps: '/api/_/integrations/installed_apps',
	}
}
export default function integrationsRoutes(server) {
    server.loadFixtures('nativeIntegrations');

    server.get(NATIVE_INTEGRATIONS.jira.fetchJiraFields, (schema) => {
        let jiraData = A(schema.db.integrations);
        return jiraData[0].createJiraIssue;
    });

    server.get(NATIVE_INTEGRATIONS.jira.installedApps, (schema) => {
        let jiraData = A(schema.db.integrations);
        return jiraData[0].installedApps;
    });
}