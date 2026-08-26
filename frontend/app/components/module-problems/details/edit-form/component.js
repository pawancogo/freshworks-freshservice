import TCPREditFormComponent from 'freshservice/Class/components/tcpr/edit-form';
import { MODULE_CONFIG } from 'freshservice/constants/problems/module-config';
import { EDIT_PROBLEM_FORM_FIELDS } from 'freshservice/constants/problems/details/edit-form';

export default class ModuleProblemsDetailsEditFormComponent extends TCPREditFormComponent {
	moduleConfig     = MODULE_CONFIG;
	formFieldsSchema = EDIT_PROBLEM_FORM_FIELDS;
}
