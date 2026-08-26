import FreshUserInfoService from 'freshservice/services/freshid-user-info';
import { set } from '@ember/object';

export default class MSPFreshUserInfoService extends FreshUserInfoService {
	changeFieldEditableValue(
		formSchema,
		isExistsInAccount,
		isExistsInOrg,
		isEditable
	) {
		let notEmailField;
		let isOrgUserAndNotDeptField;

		formSchema.fields.forEach((field, index) => {
			const notWorkSpaceField = field.name != 'workspaceId';
			notEmailField = field.name != 'primaryEmail';
			isOrgUserAndNotDeptField = isExistsInOrg && field.name != 'departmentId';

			if (
				notEmailField &&
				notWorkSpaceField &&
				(isOrgUserAndNotDeptField || isExistsInAccount || isEditable)
			) {
				set(formSchema.fields[index], 'editable', isEditable);
			}
		});
	}
}
