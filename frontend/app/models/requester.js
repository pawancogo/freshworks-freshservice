import { attr, belongsTo } from '@ember-data/model';

import User from './user';
import { htmlSafe } from '@ember/template';

export default class Requester extends User {
	@attr('string') primaryEmail;
	@attr() secondaryEmails;
	@attr('boolean') vipUser;
	// helpdeskAgent, description, departmentNames, locationName added for marketplace data api.
	@attr('boolean', { readOnly: true }) helpdeskAgent;
	@attr('string', { readOnly: true }) description;
	@attr('string', { readOnly: true }) departmentNames;
	@attr('string', { readOnly: true }) locationName;
	@attr('array', { readOnly: true }) departments;
	@attr('boolean') departmentHead;
	@attr('boolean') changeDepartmentHead;

	// 1 if the requester is system else null
	@attr('number') isSystem;

	// MSP specific attributes
	@belongsTo('workspace', { async: false }) client;

	get phoneNumber() {
		return this.workPhoneNumber || this.mobilePhoneNumber
	}

	get nameWithType() {
		let email = this.primaryEmail || this.email || '';
		return htmlSafe(`
			<div>${this.name} <span class="text-sec-small">(${this.intl.t('fs.common.requester')})</span></div>
			<div class="text-sec-small">${email}</div>
		`)
	}
}
