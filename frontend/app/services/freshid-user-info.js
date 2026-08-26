import Service, { inject as service } from '@ember/service';
import { loc } from '@ember/string';
import { set, setProperties } from '@ember/object';
import { task } from 'ember-concurrency';
import { URLS } from 'freshservice/constants/app-constants';

export default class FreshidUserInfoService extends Service {
	@service fetch;

	@(task(function* (newEmail, oldEmail='') {
		let url = loc(URLS.FRESHID_V2_USER_INFO, [ newEmail, oldEmail ]);

		return yield this.fetch.request(url);
	}).drop()) getUserInfo;

	/* 
        This method {changeFieldEditableValue} has been overridden in MSP mode,
        Ensure any further changes are updated in the overridden component class inside the msp folder.
    */
	changeFieldEditableValue(formSchema, isExistsInAccount, isExistsInOrg, isEditable) {
		let notEmailField;
		let isOrgUserAndNotDeptField;

		formSchema.fields.forEach((field, index) => {
			notEmailField = field.name != 'primaryEmail';
			isOrgUserAndNotDeptField = isExistsInOrg && field.name != 'departmentId';

			if (notEmailField && (isOrgUserAndNotDeptField || isExistsInAccount || isEditable)) {
				set(formSchema.fields[index], 'editable', isEditable);
			}
		});
	}

	setModelProperties(modelSchema, userData={}) {
		setProperties(modelSchema, {
			firstName: this.getFieldValue(userData, 'first_name'),
			lastName: this.getFieldValue(userData, 'last_name'),
			mobilePhoneNumber: this.getFieldValue(userData, 'mobile'),
			workPhoneNumber: this.getFieldValue(userData, 'phone'),
		});
	}

	getFieldValue(userData, field) {
		return userData[field] ? userData[field] : undefined;
		// Setting model properties value back to 'undefined' because when the property value is changed to null or empty string,
		// it will get added to the request automatically and BE throws error if it has any validation for those properties.
	}
}
