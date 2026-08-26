import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action, set } from '@ember/object';
import { inject as service } from '@ember/service';
import SCHEDULE_CONSTANTS from 'freshservice/constants/admin/itom/oncall-schedules';

export default class AgentPhUpdateComponent extends Component {

	learnMoreOncallManagement = SCHEDULE_CONSTANTS.SUPPORT_ARTICLE_LINKS.LEARN_MORE;
	agentIdList = [];
	reqIdList = [];
	filteredAgents = [];

	@service libphonenumber;
	@service('oncall-schedule') oncallScheduleService;
	@service flashMessages;
	@service fetch;

	@tracked agentPermission;
	@tracked requesterPermission;
	@tracked hasUpdateAgentPhBtnDisabled = true;
	@tracked isAgentExist;
	@tracked isReqExist;

	get agents() {
		if (this.filteredAgents.length) {
			return this.filteredAgents.map((agent) => {
				this.cloneAgentContact(agent, 'mobile');
				this.cloneAgentContact(agent, 'phone');
				return agent;
			});
		}
		return [];
	}
	
	get isUSPod() {
		return this.args.podRegionName === 'us';
	}

	constructor() {
		super(...arguments);
		this.agentPermission = this.oncallScheduleService.canUpdateAgentContacts();
		this.requesterPermission = this.oncallScheduleService.canUpdateRequesterContacts();
		this.filteredAgents = this.oncallScheduleService.filterContactsBasedOnPermission(this.args.invalidAgentPhList);
		this.getAgentReqIdList(this.filteredAgents);
	}

	downloadAgentCsv(agentListIds) {
		if (agentListIds.length) {
			let agentUrl = SCHEDULE_CONSTANTS.URLS.DOWNLOAD_AGENT_CSV + agentListIds.join();
			this.oncallScheduleService.downloadCsv(agentUrl);
		}
	}

	downloadReqCsv(reqListIds) {
		if (reqListIds.length) {
			let reqUrl = SCHEDULE_CONSTANTS.URLS.DOWNLOAD_REQUESTER_CSV + reqListIds.join();
			this.oncallScheduleService.downloadCsv(reqUrl);
		}
	}

	getAgentReqIdList(agents) {
		if (agents.length) {
			agents.forEach((user) => {
				if (user.agent === undefined || user.agent === true) {
					this.agentIdList.push(user.product_user_id || user.id);
				} else if (user.agent === false) {
					this.reqIdList.push(user.product_user_id);
				}
			});
		}
		this.isAgentExist = !this.agentIdList.length ? false : true;
		this.isReqExist = !this.reqIdList.length ? false : true;
	}

	cloneAgentContact(agent, type) {
		const specialChars = /[`!@#$%^&*()_+\-=[\]{};':"\\|,.<>/?~]/;
		const isLastCharSpecial = agent[type] ? specialChars.test(agent[type].charAt(agent[type].length - 1)) : false;
		if (isLastCharSpecial) {
			set(agent, `${type}Clone`, {
				'ext': '',
				'countryCode': '',
				'number': agent[type],
				'readOnly': true
			});
		} else {
			try {
				const contactNum = agent[type] ? this.libphonenumber.parsePhoneNumberWithError(agent[type]) : '';
				if (contactNum) {
					set(agent, `${type}Clone`, {
						'ext': `+${contactNum.countryCallingCode}`,
						'countryCode': contactNum.country,
						'number': contactNum.nationalNumber,
						'readOnly': false
					});
				} else {
					set(agent, `${type}Clone`, {
						'ext': '',
						'countryCode': '',
						'number': '',
						'readOnly': true
					});
				}
			} catch (error) {
				if (this.libphonenumber.isErrorInstanceOfParseError(error)) {
					set(agent, `${type}Clone`, {
						'ext': '',
						'countryCode': '',
						'number': agent[type],
						'readOnly': true
					});
				} else {
					throw error;
				}
			}
		}
	}

	@action
	onUpdateContactExt(user, type, country) {
		if (type === 'work') {
			let number = user.phoneClone.number ? user.phoneClone.number : user.phone;
			set(user, 'phoneClone', {
				'ext': country.ext,
				'countryCode': country.countryCode,
				'number': number,
				'readOnly': false
			})
		} else {
			let number = user.mobileClone.number ? user.mobileClone.number : user.mobile;
			set(user, 'mobileClone', {
				'ext': country.ext,
				'countryCode': country.countryCode,
				'number': number,
				'readOnly': false
			});
		}
		this.hasUpdateAgentPhBtnDisabled = false;
	}

	@action
	downloadInvalidAgentPh(event) {
		if (event.target.id === 'agent_download_link') {
			this.downloadAgentCsv(this.agentIdList);
		} else if (event.target.id === 'requester_download_link') {
			this.downloadReqCsv(this.reqIdList);
		}
	}

	@action
	disableSubmit(flag) {
		this.hasUpdateAgentPhBtnDisabled = flag;
	}
}