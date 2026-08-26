import AUTOMATION_SETTINGS from "freshservice/mirage/fixtures/alert_automation_settings";
import AUTOMATED_GROUPING from "freshservice/mirage/fixtures/alert_intelligence";
export default function (server) {
	server.get('/api/_/ams/alert-automation-settings', () => {
		return AUTOMATION_SETTINGS[0];
	});

	server.get('/api/_/ams/alert-intelligence', () => {
		return AUTOMATED_GROUPING[0];
	});
	server.get('/api/_/ams/alert_rules');
	server.get('/api/_/ams/alert_rules/:alert_rule_id');
}
