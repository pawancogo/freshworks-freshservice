import { hbs } from 'ember-cli-htmlbars';
import { action } from '@storybook/addon-actions';
import { getOwner } from '@ember/application';
import { on } from '@ember/object/evented';

export default {
	title: 'app-components/status-page/maintenance/details',
	component: 'AppComponents::StatusPage::Maintenance::Details',
	parameters: {
		docs: {
			description: {
				component: 'Complete maintenance details workflow including form, auto-close settings, form sections, and end confirmation modal.',
			},
		},
	},
};

const createStoreMock = () => {
	return on('init', async function () {
		const context = getOwner(this);
		const store = context.lookup('service:store');
	
		// Mock currentAccount service to enable manual closure feature
		const currentAccount = context.lookup('service:current-account');
		if (currentAccount) {
			currentAccount.hasTempFeature = function(featureName) {
				return true; // Enable feature for end maintenance button
			};
		}
		
		const statusMaintenance = store.createRecord('status-maintenance', {
			id: 1,
			title: 'Database Maintenance',
			description: 'Scheduled database maintenance window',
			startedAt: new Date('2024-01-20T09:00:00Z'),
			endedAt: new Date('2024-01-20T11:00:00Z'),
			status: 1, // In Progress status
			skipAutoCloseOnEndDate: true, // Enable manual end for testing
			impactedServices: [],
			notifications: [],
			notifyOptionsList: [],
		});

		const statusPage = store.createRecord('status-page', {
			id: 1,
			name: 'Test Status Page'
		});

		const maintenanceWindow = store.createRecord('maintenance-window', {
			id: 1,
			workspaceId: 1,
			startTime: new Date('2024-01-20T09:00:00Z'),
			endTime: new Date('2024-01-20T11:00:00Z')
		});

		// Ensure models are properly initialized before setting
		if (statusMaintenance && statusPage && maintenanceWindow) {
			this.set('statusMaintenance', statusMaintenance);
			this.set('statusPage', statusPage);  
			this.set('maintenanceWindow', maintenanceWindow);
		}
	});
};

export const Default = {
	render: (args, { globals: { loadTranslations } }) => {
		return {
			template: hbs`
				{{#if (and this.translationsLoaded this.statusMaintenance this.statusPage this.maintenanceWindow)}}
					<AppComponents::StatusPage::Maintenance::Details
						@statusPage={{this.statusPage}}
						@statusMaintenance={{this.statusMaintenance}}
						@maintenanceWindow={{this.maintenanceWindow}}
						@isMaintenanceDetailsShown={{this.isMaintenanceDetailsShown}}
						@closeScheduleMaintenanceForm={{this.closeScheduleMaintenanceForm}}
						@canUpsertChangeStatusPageMaintenance={{this.canUpsertChangeStatusPageMaintenance}}
						@canDeleteChangeStatusPageMaintenance={{this.canDeleteChangeStatusPageMaintenance}}
						@showUpdateForm={{this.showUpdateForm}}
						@onScheduleMaintenanceUpdateFormCreated={{this.onScheduleMaintenanceUpdateFormCreated}}
						@closeScheduleMaintenanceUpdateForm={{this.closeScheduleMaintenanceUpdateForm}}
						@setReloadData={{this.setReloadData}}
						@reloadData={{this.reloadData}}
						@onScheduleMaintenanceSaved={{this.onScheduleMaintenanceSaved}}
						@statusUpdateModel={{this.statusUpdateModel}}
						@defaultFieldsWithCustomLabel={{this.defaultFieldsWithCustomLabel}}
						@fromChangePage={{this.fromChangePage}}
						@changeModel={{this.changeModel}}
					/>
				{{/if}}
			`,
			context: {
				...args,
				loadTranslations: loadTranslations(),
				createStoreMock: createStoreMock(),
			},
		};
	},

	name: 'Default',

	args: {
		isMaintenanceDetailsShown: true,
		canUpsertChangeStatusPageMaintenance: true,
		canDeleteChangeStatusPageMaintenance: true,
		closeScheduleMaintenanceForm: action('close-form'),
		showUpdateForm: action('show-update-form'),
		onScheduleMaintenanceUpdateFormCreated: action('maintenance-update-form-created'),
		closeScheduleMaintenanceUpdateForm: action('close-maintenance-update-form'),
		setReloadData: action('set-reload-data'),
		reloadData: false,
		onScheduleMaintenanceSaved: action('maintenance-saved'),
		statusUpdateModel: null,
		defaultFieldsWithCustomLabel: {},
		fromChangePage: false,
		changeModel: null,
	},
};

export const WithFormComponents = {
	render: (args, { globals: { loadTranslations } }) => {
		return {
			template: hbs`
				{{#if (and this.translationsLoaded this.statusMaintenance)}}
					<div style="padding: 20px;">
						<h4>Form Components Preview</h4>
						
						<AppComponents::StatusPage::Maintenance::Form::FormSection
							@schema={{this.changePeriodSchema}}
						>
							<div style="padding: 10px; background: #f9f9f9; border-radius: 4px;">
								Duration Settings Content
							</div>
						</AppComponents::StatusPage::Maintenance::Form::FormSection>

						<AppComponents::StatusPage::Maintenance::Form::FormSection
							@schema={{this.autoCloseSchema}}
						>
							<AppComponents::StatusPage::Maintenance::Form::AutoCloseOnEndDateToggle
								@model={{this.statusMaintenance}}
								@fieldOptions={{this.fieldOptions}}
							/>
						</AppComponents::StatusPage::Maintenance::Form::FormSection>
					</div>
				{{/if}}
			`,
			context: {
				...args,
				loadTranslations: loadTranslations(),
				createStoreMock: createStoreMock(),
				changePeriodSchema: { fieldOptions: { id: 'changePeriod' } },
				autoCloseSchema: { fieldOptions: { id: 'autoCloseOnEndDateSettings' } },
				fieldOptions: { onToggle: action('toggle-changed') },
			},
		};
	},

	name: 'Form Components',

	args: {},
};