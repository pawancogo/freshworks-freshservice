/*
currently, this constants is used for ember dashboard to ember ticket list page transition
It can be utilized for transition to other components also
*/

const EMBER_ROUTES = {
	dashboard: {
		index: {
			name: 'dashboard.index'
		}
	},
	tickets: {
		index: {
			name: 'tickets.view.index'
		},
		view: { // filter
			name: 'tickets.view.show'
		},
		show: 'tickets.show'
	},
	clients: {
		index: {
			name: 'clients.view.index'
		},
	},
	onboarding: {
		index: {
			name: 'employees.onboarding.view.index'
		},
		view: { // filter
			name: 'employees.onboarding.view.show'
		}
	},
	offboarding: {
		index: {
			name: 'employees.offboarding.view.index'
		},
		view: { // filter
			name: 'employees.offboarding.view.show'
		}
	},
	journeys: {
		index: {
			name: 'journeys.requests.view.index'
		},
		view: { // filter
			name: 'journeys.requests.view.show'
		},
		activities: {
			index: {
				name: 'journeys.activities.view.index'
			},
			view: { // filter
				name: 'journeys.activities.view.show'
			}
		}
	},
	problems: {
		index: {
			name: 'problems.view.index'
		},
		view: { // filter
			name: 'problems.view.show'
		}
	},
	changes: {
		index: { name: 'changes.view.index' },
		view: { name: 'changes.view.show' }
	},
	releases: {
		view: { name: 'releases.view.show' }
	},
	alert_integration: {
		index: {
			name: 'admin.itom.alert-integrations.index'
		},
		show: {
			name: 'admin.itom.alert-integrations.show'
		},
		sources: {
			name: 'admin.itom.alert-integrations.sources'
		},
		advanced_settings: {
			name: 'admin.itom.alert-integrations.advanced-settings'
		},
		alert_payload: {
			name: 'admin.itom.alert-integrations.alert-payload'
		}
	},
	alerts: {
		name: 'alerts',
		index: {
			name: 'alerts.index'
		}
	},
	oncall_schedule: {
		name: 'admin.itom.oncall-schedules',
		index: {
			name: 'admin.itom.oncall-schedules.index'
		},
		show: {
			name: 'admin.itom.oncall-schedules.show'
		}
	},
	services: {
		index: {
			name: 'services.index'
		},
		show: {
			name: 'services.show',
			alert_configurations: {
				name: 'services.show.alert-configurations'
			}
		},
		view: {
			index: {
				name: 'services.view.index'
			},
			show: {
				name: 'services.view.show'
			}
		},
		potential: {
			index: {
				name: 'services.potential-services'
			}
		}
	},
	tasks: {
		index: {
			name: 'tasks.index'
		},
		view: {
			index: {
				name: 'tasks.view.index'
			},
			show: {
				name: 'tasks.view.show'
			}
		}
	},
	cloudAssets: {
		index: {
			name: 'cloud-assets.index'
		},
		view: {
			index: {
				name: 'cloud-assets.view.index'
			},
			show: {
				name: 'cloud-assets.view.show'
			}
		}
	}
}

export {
	EMBER_ROUTES
}
