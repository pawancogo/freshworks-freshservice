import Controller from '@ember/controller';
import htmlEscape from 'freshservice/utils/html-escape';

import { action } from "@ember/object";
import { tracked } from "@glimmer/tracking";
import { inject as service } from '@ember/service';
import { IFRAME_CHANNEL_LIST, IFRAME_EVENTS } from "freshservice/constants/iframe";
import { PROFICIENCY_LEVELS, DIALOG_TYPE } from 'freshservice/constants/admin/manage-skills';

export default class AgentsSkillsIndexController extends Controller {
	@service iframe;
	@service intl;
	@service currentUser;
	@service currentAccount;

	@tracked showAssociateButton;
	@tracked listApi;
	@tracked onCancelConfirmCB;
	@tracked canShowPage;

	get canAssociateSkills() {
		return this.currentUser.hasAbility('manage_agent_skills', this.currentAccount.currentWorkspaceId) && this.showAssociateButton;
	}

	get allProficiencyOptions() {
		return PROFICIENCY_LEVELS.map((proficiency) => ({
			...proficiency,
			label: this.intl.t(proficiency.label)
		}))
	}

	get actionHandlers() {
		return {
			REFRESH_LIST: this.onRefreshList,
			RESET_SKILL_SWITCH_STATE: this.onResetSkillSwitch,
			TAB_VIEW_CHANGE: this.onTabViewChange,
			REFRESH_VIEW_SKILLS_SAVED: this.onRefreshViewSkillsSaved
		}
	}

	constructor() {
		super(...arguments);
		this.iframe.registerIframeEvent(IFRAME_CHANNEL_LIST.USER_SKILLS_LIST, {
			[IFRAME_EVENTS.UPDATED]: this.onUpdateMessageHandler
		});
	}


	@action
	showTopAssociateBtn(canShow) {
		this.showAssociateButton = canShow;
	}

	@action
	registerListApi(listApi) {
		this.listApi = listApi;
	}

	@action
	flashMessageHandler(type, message) {
		this.iframe.triggerEvent([IFRAME_EVENTS.TOASTER_MSG], {
			type,
			message
		});
	}

	@action
	showConfirmDissociateModal({ skills, isInlineAction, listApi }) {
		this.listApi = listApi;

		const baseI18nKey = 'fs.assignment_policies.manage_skills.dissociate_confirm_dialog';
		const title = this.intl.t('fs.assignment_policies.manage_skills.dissociate_confirm_dialog.title', { count: skills.length })
		const confirmMessage = isInlineAction
			? this.intl.t(`${baseI18nKey}.message_inline`, { skillTitle: htmlEscape(`${skills[0].intent} | ${skills[0].entities}`) })
			: this.intl.t(`${baseI18nKey}.message_bulk`, { count: skills.length });

		this.iframe.triggerEvent([IFRAME_EVENTS.SHOW_CONFIRM_MODAL], {
			modalType: DIALOG_TYPE.SKILL_DISSOCIATE,
			isInlineAction,
			selectedSkills: [...skills],
			title,
			confirmMessage,
			submitLabel: this.intl.t('fs.common.modules.associations.dissociate'),
		});
	}

	@action
	showConfirmSkillEnableModal({ skills, isInlineAction, onCancelConfirmCB, listApi }) {
		this.listApi = listApi;
		this.onCancelConfirmCB = onCancelConfirmCB;

		const baseI18nKey = 'fs.assignment_policies.manage_skills.enable_skill_dialog';
		const disabledSkillCount = skills.filter((skill) => !skill.enable).length;
		const title = this.intl.t('fs.assignment_policies.manage_skills.enable_skill_dialog.title', { count: skills.length });
		const dialogMessage = isInlineAction
			? this.intl.t(`${baseI18nKey}.sub_title_inline`)
			: this.intl.t(`${baseI18nKey}.sub_title_bulk`, { count: disabledSkillCount });

		this.iframe.triggerEvent([IFRAME_EVENTS.SHOW_CONFIRM_MODAL], {
			modalType: DIALOG_TYPE.SKILL_ENABLE,
			isInlineAction,
			selectedSkills: [...skills],
			title,
			confirmMessage: dialogMessage,
			submitLabel: this.intl.t('fs.assignment_policies.manage_skills.enable_skill_dialog.confirm_btn_title'),
			allProficiencyOptions: this.allProficiencyOptions
		})
	}

	@action
	showAssociateSkillsModal() {
		this.iframe.triggerEvent([IFRAME_EVENTS.SHOW_CONFIRM_MODAL], {
			modalType: DIALOG_TYPE.SKILL_ASSOCIATE
		});
	}

	@action
	onUpdateMessageHandler(payload) {
		this.actionHandlers[payload.updateActionType]?.(payload.data);
	}

	@action
	onRefreshList() {
		// refresh the list on this action received
		this.listApi.refreshList?.();
	}

	@action
	onResetSkillSwitch() {
		this.onCancelConfirmCB?.();
	}

	@action
	onTabViewChange(data) {
		this.canShowPage = data.isShow;
	}

	@action
	onRefreshViewSkillsSaved() {
		this.listApi?.refreshList?.()
	}
}
