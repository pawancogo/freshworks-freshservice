import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

const WORKSPACE_MAPPING_OPTIONS = {
	ALL: 'all',
	SPECIFIC: 'specific'
};

export default class AdminPortalsCreatePortalSliderComponent extends Component {
	@service intl;
	@service workspaces;
	@service fetch;
	@service currentAccount;
	@service flashMessages;
	@service router;

	@tracked portalName = '';
	@tracked selectedMappingOption = WORKSPACE_MAPPING_OPTIONS.ALL;
	@tracked selectedWorkspaces = [];
	@tracked isSubmitting = false;
	@tracked portalNameError = '';
	@tracked workspacesError = '';

	get workspaceMappingOptions() {
		return [
			{ id: WORKSPACE_MAPPING_OPTIONS.ALL, name: this.intl.t('fs.portals.create.all_workspaces') },
			{ id: WORKSPACE_MAPPING_OPTIONS.SPECIFIC, name: this.intl.t('fs.portals.create.specific_workspaces') }
		];
	}

	get availableWorkspaces() {
		return this.workspaces.allWorkspaces;
	}

	get isSpecificWorkspaces() {
		return this.selectedMappingOption === WORKSPACE_MAPPING_OPTIONS.SPECIFIC;
	}

	get isSubmitDisabled() {
		if (!this.portalName?.trim()) {
			return true;
		}
		if (this.isSpecificWorkspaces && this.selectedWorkspaces.length === 0) {
			return true;
		}
		return this.isSubmitting;
	}
	
	get submitButtonText() {
		return this.isSubmitting
			? this.intl.t('fs.portals.create.submitting')
			: this.intl.t('fs.portals.create.submit_btn');
	}

	@action
	onMappingOptionChange(option) {
		this.selectedMappingOption = option.id;
		if (option.id === WORKSPACE_MAPPING_OPTIONS.ALL) {
			this.selectedWorkspaces = [];
		}
	}

	@action
	onWorkspacesChange(workspaces) {
		this.selectedWorkspaces = workspaces;
		if (this.workspacesError) {
			this.workspacesError = '';
		}
	}

	@action
	onPortalNameChange(event) {
		this.portalName = event.target.value;
		if (this.portalNameError) {
			this.portalNameError = '';
		}
	}

	@action
	async onSubmit() {
		// Clear previous errors
		this.portalNameError = '';
		this.workspacesError = '';
		
		// Validate portal name
		if (!this.portalName?.trim()) {
			this.portalNameError = this.intl.t('fs.blank');
			return;
		}
		
		// Validate workspaces when "Specific workspaces" is selected
		if (this.isSpecificWorkspaces && this.selectedWorkspaces.length === 0) {
			this.workspacesError = this.intl.t('fs.blank');
			return;
		}

		if (this.isSubmitDisabled) return;

		this.isSubmitting = true;

		const payload = {
			portal: {
				name: this.portalName.trim(),
				mapped_workspaces: this.selectedMappingOption,
				...(this.isSpecificWorkspaces && {
					workspace_display_ids: this.selectedWorkspaces.map(ws => parseInt(ws.id))
				})
			}
		};

		try {
			const response = await this.fetch.request('/portals', {
				method: 'POST',
				body: payload
			});
			const portalId = response.portal.id;
			const isPortalDesigner = response.portal?.portal_designer;
			const successMsg = this.intl.t('fs.portals.create.success');
			if (isPortalDesigner) {
				this.router.transitionTo('portal-customise.index', portalId);
			
			} else {
				window.location.href = `/admin/portal/${portalId}/template#portal-settings`;
			}
			this.flashMessages.success(successMsg);
			this.args.onClose?.();
		} catch (error) {
			const errorMessage = error?.payload?.errors?.[0]?.message || this.intl.t('fs.errors.something_went_wrong');
			this.flashMessages.danger(errorMessage);
			// Keep slider open on error - don't close it
		} finally {
			this.isSubmitting = false;
		}
	}

	@action
	onClose() {
		this.resetForm();
		this.args.onClose?.();
	}

	resetForm() {
		this.portalName = '';
		this.selectedMappingOption = WORKSPACE_MAPPING_OPTIONS.ALL;
		this.selectedWorkspaces = [];
		this.portalNameError = '';
		this.workspacesError = '';
	}
}

