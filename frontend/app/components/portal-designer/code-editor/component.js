import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { set, get } from '@ember/object';
import { inject as service } from '@ember/service';
import EDITOR_PLACEHOLDERS_LIST from 'freshservice/constants/portal-designer/editor-placeholders';
import DESIGNER_PLACEHOLDERS_LIST from 'freshservice/constants/portal-designer/designer-placeholders';
import PAGE_SWITCHER_SECTIONS from 'freshservice/constants/portal-designer/pages';
import { EDITOR_CODE_MODE } from 'freshservice/constants/portal-designer';

export default class PortalDesignerCodeEditorComponent extends Component {
	@service intl;
	@service store;
	@service flashMessages;
	@service currentAccount;
	@service('portal-builder') builder;

	pageConstants = PAGE_SWITCHER_SECTIONS(this.intl)
	EDITOR_PLACEHOLDERS = EDITOR_PLACEHOLDERS_LIST(this.intl);
	DESIGNER_PLACEHOLDERS = DESIGNER_PLACEHOLDERS_LIST(this.intl);
	@tracked editorMode = this.codeMode;
  @tracked editorPageCode = this.currentPage; //* Initial page code
  updatedPageCode = this.editorPageCode; //* Last updated code
	savedEditorCode = this.editorPageCode; //* Last saved page code
  @tracked placeholdersData = this.availablePlaceholders;
  @tracked showFullScreen = false;
  @tracked selectedPlaceholder;
  @tracked isPlaceholderStateActive = false;
  @tracked errorMessage = '';

  get codeMode(){
		return EDITOR_CODE_MODE[this.args.page] || EDITOR_CODE_MODE['default'];
  }

  get currentPage(){
		//? lookup in path->API mapping constants
    return get(this.args.model.content, this.pageConstants.PATH_API_CONSTANTS[this.args.page]) || "";
  }

  get shouldAddApprovalGroupName(){
    return this.currentAccount.hasTempFeature('parallel_approvals') && this.args.page === 'pending-approvals';
  }

  get availablePlaceholders(){
		let placeholders =  this.EDITOR_PLACEHOLDERS[this.args.page] || [];
		let result = [...placeholders, ...this.DESIGNER_PLACEHOLDERS];
		if (this.shouldAddApprovalGroupName) {
			// Remove code and move this to `EDITOR_PLACEHOLDERS_LIST` during `parallel_approvals` flag cleanup
			const groupNamePlaceholder = {
				name: this.intl.t('portal_designer.placeholders.approval_group_name'),
				value: '{{group_name}}'
			};
			if (!result[0].placeholders.some(p => p.value === '{{group_name}}')) {
				result[0].placeholders.push(groupNamePlaceholder);
			}
		}
		return result;
  }

  get editorPageHeading(){
		//? lookup in path->translation constants
    return this.pageConstants.PATH_TRANSLATION_CONSTANTS[this.args.page];
  }

	@action
	updateUnsavedChanges(){
		this.builder.initUnsavedChanges();
		set(this.builder.unsavedChanges, `content.${this.pageConstants.PATH_API_CONSTANTS[this.args.page]}`, this.updatedPageCode);
	}

	@action
	updateEditorProps(){
		this.placeholdersData = this.availablePlaceholders;
		if(this.selectedPlaceholder) this.selectedPlaceholder = '';
		if(this.editorMode !== this.codeMode) this.editorMode = this.codeMode;
		this.editorPageCode = this.currentPage; //* Updating editorPageCode on Page Change. As it is tracked, this will update the 'value' attribute in code mirror
		this.savedEditorCode = this.editorPageCode;
	}

	@action
	updateEditorCode(){
		this.savedEditorCode = this.currentPage; //* Updating savedEditorCode When the model is updated as udpating the editorCode will update value in code-mirror which again triggers onUpdate.
	}

  @action
  onUpdate(updatedValue) {
		this.updatedPageCode = updatedValue; //?tracking updated value in updatedPageCode

		if(this.updatedPageCode === this.savedEditorCode && !this.builder.unsavedChanges) return; //*code not changed. Checking 'unsavedChanges' as code could have changed and reverted back to the saved state.

		if(this.args.page === 'custom-css' || this.args.page === 'head'){ //?No need to check hbs syntax issues on css page & head page
			this.updateUnsavedChanges();
			return;
		}

		//* Using try catch to catch the errors and display, as hbs parser will throw error if there are any syntax issues
		try {
			window.Handlebars.parse(this.updatedPageCode);
			this.errorMessage='';
			this.updateUnsavedChanges();
		} catch (error) {
			/* eslint-disable no-console */
			console.error(error);
			this.errorMessage = error.message.split('\n').splice(0, 2).join(' ');
		}
  }

  @action
  toggleFullScreen(){
    if(this.selectedPlaceholder) this.selectedPlaceholder = '';
    this.showFullScreen = !this.showFullScreen;
  }

  @action
  togglePlaceholderState(){
    this.isPlaceholderStateActive = !this.isPlaceholderStateActive
  }

  @action
  onPlaceholderClick(event){
    this.selectedPlaceholder = event.currentTarget.dataset['placeholder'];
  }

	//* Programatically clicks preview button when used keyboard shotcut
	@action
	onPreview(){
		let previewButton = document.getElementById("designer_preview_button");
		if(previewButton) previewButton.click();
	}

	//* Programatically clicks save button when used keyboard shotcut
	@action
	onSave(){
		let saveButton = document.getElementById("designer_save_button");
		if(saveButton) saveButton.click();
	}
}
