const ALERT_FILTER_FIELDS = {
	workspace_id: {
		condition: 'workspace_id',
		operator: 'is_in',
		//type: 'default',
	},
	occurrence_time: {
		condition: 'occurrence_time',
		operator: 'is',
		//type: 'default',
	},
	updated_at: {
		condition: 'updated_at',
		operator: 'is',
		//type: 'default'
	},
	resource: {
		condition: 'resource',
		operator: 'is_in',
		//type: 'default'
	},
	severity: {
		condition: 'severity',
		operator: 'is_in',
		//type: 'default'
	},
	tags: {
		condition: 'tags',
		operator: 'is_in',
		//type: 'default'
	},
	status: {
		condition: 'status',
		operator: 'is_in',
		//type: 'default'
	},
	integration_id: {
		condition: 'integration_id',
		operator: 'is_in',
		//type: 'default'
	},
	asset_id: {
		condition: 'asset_id',
		operator: 'is_in',
		//type: 'default'
	},
	acknowledged_by: {
		condition: 'acknowledged_by',
		operator: 'is_in',
		//type: 'default'
	},
	incident_id: {
		condition: 'incident_id',
		operator: 'is',
		//type: 'default'
	},
	suppressed: {
		condition: 'suppressed',
		operator: 'is'
	}
}

export {
	ALERT_FILTER_FIELDS
}
