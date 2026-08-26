export default [
{
	"id": 11,
	"name": "DataDog Staging Rule",
	"description": "DataDog APM for Staging",
	"incidentCreateRule": [{
		"value": ["host1", "host2"],
		"operator": "contains",
		"property": "resource"
	}, {
		"value": [{
			"value": "1",
			"operator": "consecutive",
			"property": "severity_conditional"
		}, {
			"value": ["warning", "critical", "error"],
			"operator": "is",
			"property": "severity"
		}],
		"operator": "nested",
		"property": "severity"
	}, {
		"value": ["cpu", "memory"],
		"operator": "contains",
		"property": "metric_name"
	}, {
		"value": ["datadog", "staging"],
		"operator": "contains",
		"property": "alert_tag"
	}, {
		"value": ["high", "99"],
		"operator": "contains",
		"property": "message"
	}, {
		"value": [{
			"id": 91,
			"value": "DataDog APM 45"
		}],
		"operator": "includes",
		"property": "integration_name"
	}, {
		"value": [{
			"value": ["us-east"],
			"operator": "contains",
			"property": "region"
		}, {
			"value": ["payment"],
			"operator": "contains",
			"property": "service"
		}, {
			"value": ["true"],
			"operator": "contains",
			"property": "webhook"
		}, {
			"value": ["failed"],
			"operator": "contains",
			"property": "snapshot"
		}, {
			"value": ["high"],
			"operator": "contains",
			"property": "connection_level"
		}],
		"operator": "nested",
		"property": "additional_info"
	}],
	"active": true,
	"actions": {
		"note": "<p><strong>Critical</strong></p>",
		"tags": [{"value":"staging"}],
		"impact": 1,
		"status": 2,
		"subject": "DataDog - Staging - Critical",
		"urgency": 1,
		"priority": 1,
		"mark_as_resolved": false,
		"group": {
			"id": 14,
			"value": "Admin Team"
		},
		"department": {
			"id": 9085
		},
		"category": "Hardware",
		"sub_category": "Computer",
		"item_category":  "Mac"
	},
	"precedence": 19
}, 
{
	"id": 12,
	"name": "DataDog Staging Rule",
	"description": "DataDog APM for Staging",
	"incidentCreateRule": [{
		"value": ["host1", "host2"],
		"operator": "contains",
		"property": "resource"
	}],
	"active": true,
	"actions": {
		"note": "",
		"tags": [],
		"impact": null,
		"status": null,
		"subject": null,
		"urgency": null,
		"priority": null,
		"mark_as_resolved": true,
		"group": null,
		"department": null,
		"category": null,
		"sub_category": null,
		"item_category":null
	},
	"precedence": 18
},
{
	"id": 13,
	"name": "DataDog Staging Rule",
	"description": "DataDog APM for Staging",
	"incidentCreateRule": [{
		"value": ["host1", "host2"],
		"operator": "contains",
		"property": "resource"
	}],
	"active": true,
	"actions": {
		"note": "Sample Notes",
		"tags": [],
		"impact": null,
		"status": null,
		"subject": null,
		"urgency": null,
		"priority": null,
		"mark_as_resolved": false,
		"group": null,
		"department": null,
		"category": null,
		"sub_category": null,
		"item_category": null
	},
	"precedence": 18
}]
