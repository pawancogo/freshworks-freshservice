import { hbs } from 'ember-cli-htmlbars';
import { action } from '@storybook/addon-actions';
import { getOwner } from '@ember/application';
import { on } from '@ember/object/evented';

export default {
	title: 'app-components/status-page/disruption/widget',
	component: 'AppComponents::StatusPage::Disruption::Widget',
	parameters: {
		docs: {
			description: {
				component: 'Status page disruption widget - complete flow with modals.',
			},
		},
		layout: 'padded',
	},
};

// Helper to initialize mock data
const initializeMockData = () => {
	return on('init', function () {
		const store = getOwner(this).lookup('service:store');

		// Create mock status pages
		this.mockStatusPages = [];
		for (let i = 1; i <= 3; i++) {
			const statusPage = store.createRecord('status-page', {
				id: i,
				name: `Status Page ${i}`,
				domain: `page${i}.status.com`,
			});
			this.mockStatusPages.push(statusPage);
		}

		// Create mock maintenance
		this.statusMaintenances = [];
		for (let i = 1; i <= 3; i++) {
			const statusPage = this.mockStatusPages[i - 1];
			const maintenance = store.createRecord('status-maintenance', {
				id: i,
				humanDisplayId: `#SM-${1000 + i}`,
				title: `Maintenance ${i}`,
				description: `Description for maintenance ${i}`,
				startedAt: new Date(Date.now() - i * 24 * 60 * 60 * 1000),
				endedAt: new Date(Date.now() + i * 24 * 60 * 60 * 1000),
				status: 1,
				statusPage: statusPage,
			});
			this.statusMaintenances.push(maintenance);
		}

		// Format disruptions
		this.disruptions = this.statusMaintenances.map((maintenance) => {
			return {
				item: maintenance,
				humanDisplayId: maintenance.get('humanDisplayId'),
				title: maintenance.get('title'),
				name: `${maintenance.get('title')} - Details`,
				dateInfo: `Started ${new Date(maintenance.get('startedAt')).toLocaleDateString()}`,
				statusDetails: {
					statusClass: 'in-progress',
					labelKey: 'fs.status_page.maintenance.status.in_progress',
				},
			};
		});

		// Widget config
		this.widgetConfig = {
			publishBtnText: 'Publish Maintenance',
			publishBtnTooltipText: 'Maximum maintenance limit reached',
			isLimitReached: false,
			hasUpsertPermission: true,
			hasDisruptionsToUpdate: true,
		};

		// Modal state
		this.isDisruptionListOpen = false;
		this.isStatusPagesOpen = false;
		this.disruptionListMode = 'details';

		// Action handlers (mimic maintenance component)
		this.showMaintenanceDetails = (selectedMaintenance) => {
			action('maintenance-card-clicked')(selectedMaintenance);
		};

		this.showDisruptionsListForDetails = () => {
			this.set('disruptionListMode', 'details');
			this.set('isDisruptionListOpen', true);
			action('show-more-clicked')();
		};

		this.showDisruptionsListForUpdate = () => {
			this.set('disruptionListMode', 'update');
			this.set('isDisruptionListOpen', true);
			action('post-update-clicked')();
		};

		this.handleDisruptionSelect = (selectedMaintenance) => {
			if (this.disruptionListMode === 'details') {
				this.showMaintenanceDetails(selectedMaintenance);
			}
			action('disruption-selected')(selectedMaintenance);
		};

		this.closeDisruptionsList = () => {
			this.set('isDisruptionListOpen', false);
		};

		this.showStatusPagesList = () => {
			this.set('isStatusPagesOpen', true);
			action('show-status-pages-clicked')();
		};

		this.closeStatusPagesModal = () => {
			this.set('isStatusPagesOpen', false);
		};

		this.handleStatusPageSelect = (statusPage) => {
			action('status-page-selected')(statusPage);
			this.set('isStatusPagesOpen', false);
		};
	});
};

export const Default = {
	render: (args, { globals: { loadTranslations } }) => {
		return {
			template: hbs`
				<div id="ember-testing"></div>
				{{#if (and this.translationsLoaded this.disruptions)}}
					<div style="max-width: 600px; margin: 20px auto;">
						<h3 style="margin-bottom: 20px;">Status Page Disruption Widget</h3>
						
						<div class="status-page-widget">
							<AppComponents::StatusPage::Disruption::Widget
								@config={{this.widgetConfig}}
								@disruptions={{this.disruptions}}
								@onDisruptionSelect={{this.showMaintenanceDetails}}
								@showDisruptionsListForDetails={{this.showDisruptionsListForDetails}}
								@showDisruptionsListForUpdate={{this.showDisruptionsListForUpdate}}
								@showStatusPagesList={{this.showStatusPagesList}}
							/>
						</div>

						{{!-- Disruption List Modal --}}
						{{#if this.isDisruptionListOpen}}
							<AppComponents::StatusPage::Disruption::ListModal
								@isOpen={{this.isDisruptionListOpen}}
								@disruptionType="maintenance"
								@disruptions={{this.disruptions}}
								@config={{this.widgetConfig}}
								@onClose={{this.closeDisruptionsList}}
								@onDisruptionSelect={{this.handleDisruptionSelect}}
								@disruptionListMode={{this.disruptionListMode}}
								@onPublishClick={{this.showStatusPagesList}}
								@isLoading={{false}}
							/>
						{{/if}}

						{{#if this.isStatusPagesOpen}}
							<AppComponents::StatusPage::ListModal
								@isOpen={{this.isStatusPagesOpen}}
								@disruptionType="maintenance"
								@statusPages={{this.mockStatusPages}}
								@onClose={{this.closeStatusPagesModal}}
								@onStatusPageSelect={{this.handleStatusPageSelect}}
								@isLoading={{false}}
							/>
						{{/if}}
					</div>
				{{/if}}
			`,
		context: {
			...args,
			loadTranslations: loadTranslations(),
			initializeMockData: initializeMockData(),
		},
		};
	},

	name: 'Complete Flow',

	args: {},
};
