import TCPREditFormComponent from 'freshservice/Class/components/tcpr/edit-form';
import { MODULE_CONFIG } from 'freshservice/constants/releases/module-config';
import { EDIT_RELEASE_FORM_FIELDS } from 'freshservice/constants/releases/details/edit-form';

export default class ModuleReleasesDetailsEditFormComponent extends TCPREditFormComponent {
	moduleConfig     = MODULE_CONFIG;
	formFieldsSchema = [...EDIT_RELEASE_FORM_FIELDS];

	moduleBased = {
		addCommonFieldOpts: false,
		validationFields : [],
		schemaFields     : []
	};

	get initRequester() {
		return false;
	}
}
