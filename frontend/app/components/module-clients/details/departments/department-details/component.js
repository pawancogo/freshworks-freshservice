import Component from '@glimmer/component';
import { tracked, } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import TimeUtil from 'freshservice/utils/time-util';

// import { SEARCH_CONSTANTS } from "freshservice/constants/tickets/conversation";
// import { appendAutoCompleteQueryParams } from 'freshservice/utils/workspace';

export default class ClientDepartmentHeadDetailsComponent extends Component {
	@service store;
	@tracked departmentModel = {};
	@tracked members = [];
	@service flashMessages;
	@service fetch;
	@service intl;
	@service currentAccount;
	@service('clients') clientsService;
	@service router;
	@service moment;
	@service('date-time-formats') dateTimeFormatsService;


	//todo
	// get lookupURL() {
	// 	return appendAutoCompleteQueryParams({
	// 		basePath: `/${SEARCH_CONSTANTS.SEARCH_REQUESTER_URL}`,
	// 		workspaceId: this.args.clientId,
	// 		currentAccount: this.currentAccount
	// 	});
	// }

	// FOR TASKS ON PAGE LOAD & INITIAL SHIMMER
	get isInitDataLoading() {
		return this.getDepartmentDetails.isRunning;
	}

	constructor() {
		super(...arguments);
		this.getDepartmentDetails.perform();
		this.getAssociatedMembers.perform();
	}

	formattedCustomFieldValue(field, value) {
		const type = field.dom_type;
		let formattedValue = null;
		switch(type) {
			case 'checkbox':
				formattedValue = this.intl.t(`fs.common.${value ? 'yes' : 'no'}`);
				break;
			case 'date_time':
				formattedValue = TimeUtil.formatDate(value, this.dateTimeFormatsService.getFormat['dateTimeWithoutSecsAt'], this.moment);
				break;
			case 'url':
				formattedValue = value ? `<a href="${value}" target="_blank" rel="noopener noreferrer">${value}</a>` : '-';
				break;
			case 'dropdown_blank':
				formattedValue = value && field.choices?.find?.(choice => choice.name === value) ? value : '-';
				break;
			default:
				formattedValue = value;
		}
		return formattedValue;
	}

	get additionalInfo() {
		const departmentFormFields = this.store.peekAll('department-form-field');
		const customFields = this.departmentModel.customFields;

		return departmentFormFields
			.filter(field => !field.default)
			.map(field => ({
				label: field.label,
				value: this.formattedCustomFieldValue(field, customFields[field.name]),
				type: field.dom_type
			}));
	}

	@task(function* () {
		try {
			this.departmentModel = yield this.store.findRecord(
				'department',
				this.args.departmentId,
				{
					adapterOptions: {
						clientId: this.args.clientId,
					},
				}
			);
		} catch (err) {
			this.args.backCallback?.();
			this.router.transitionTo({
				queryParams: {
					selected_item: null
				}
			});
			if (err.errors?.[0]?.status === '404') {
				this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
				return;
            }
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}) getDepartmentDetails;

	// TODO
	// @action
	// updateLookup(model, propertyName, option){
	// 	if (this.members?.length && this.members.find(member => member.id === option.id)) {
	// 		return;// return if member already associated
	// 	}
	// 	option.name = option.value;// avatar user component expects name hence setting this
	// 	this.addMember.perform(option);
	// }

	// TODO
	// @task(function* (member) {
	// 	yield this.fetch.request(`/itil/departments/${this.args.departmentId}/add_member`, {
	// 		method: 'POST',
	// 		headers: {
	// 			'accept': 'application/json',
	// 			'content-type': 'application/json',
	// 		},
	// 		body: { member_id: `${member.id}` },
	// 	}, true).then(() => {
	// 		this.members = [...this.members, member];
	// 	}).catch(() => {
	// 		this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
	// 	});
	// }) addMember;

	// TODO
	// @task(function* (member) {
	// 	yield this.fetch.request(`/itil/departments/${this.args.departmentId}/detach_user?user_id=${member.id}`, {
	// 		method: 'POST',
	// 		headers: {
	// 			'accept': 'application/json',
	// 			'content-type': 'application/json',
	// 		},
	// 	}, true).then(() => {
	// 		this.members = this.members.filter(obj => obj.id !== member.id );
	// 	}).catch(() => {
	// 		this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
	// 	});
	// }) removeMember;

	@task(function* () {
		yield this.fetch.request(`/itil/departments/${this.args.departmentId}/department_users`, {
			method: 'GET',
			headers: {
				'accept': 'application/json',
				'content-type': 'application/json',
			}
		}, true)
		.then(response => response.json())
		.then((data) => {
			this.members = data.users.map((obj => obj.user));
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}) getAssociatedMembers;

}