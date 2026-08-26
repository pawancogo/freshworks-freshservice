import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { action, set, setProperties } from '@ember/object';
import { inject as service } from '@ember/service';
import { pluralize } from 'ember-inflector';
import { buildValidations } from 'ember-cp-validations';
import { htmlSafe } from '@ember/template';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

import {
    API_URLS,
    SELECT_APPROVERS_OPTION,
    GROUP_OPTIONS,
    MODULE_SELECT_APPROVERS,
    APPROVAL_GROUP_FORM,
    CREATE_GROUP_FORM_FIELD_VALIDATORS,
    CREATE_GROUP_FORM_ERROR_MESSAGES,
    N0_MEMBERS_GROUP_WARNING,
    APPROVAL_TYPE,
    APPROVAL_ID_BY_KEY,
    APPROVAL_ID_BY_TYPE
} from 'freshservice/constants/common/approvals';
import translatePaths from 'freshservice/utils/translate-path-value';
import { buildUrl } from 'freshservice/utils/common';
const GROUP_PAGE_SIZE = 30;

export default class EntityDetailsApprovalsGroupCreateComponent extends Component {
    @service intl;
    @service fetch;
    @service flashMessages;
    @service store;
    @service currentAccount;
    @service currentUser;

    @tracked options = [];
    @tracked groupsSelected = [];
    @tracked existingApprovalsGroup = [];
    @tracked formModel;
    @tracked formSchema;
    @tracked validationsJson = {};
    @tracked showCancelApprovalConfirmation = false;

    cancelApprovalIndex = null;

    constructor() {
        super(...arguments);
        this.setInitialOptions.perform();

        this.formSchema = Object.assign({}, APPROVAL_GROUP_FORM);
        translatePaths(this.formSchema, this.intl);
        this.createApprovalModelSchema();

        // Fetch approval template for the email content
        this.fetchApprovalTemplate.perform();

        if (this.approvalGroup) {
            this.setEditForm();
        }
    }

    get model() {
        return this.args.model;
    }

    get submitDisabled() {
        // During creation, the submit button should be disabled if no approvers are selected.
        // However, during editing, the submit button can remain enabled if there are existing approvers.
        return this.selectedMemberIds.length === 0 && this.existingApprovalsGroup.length === 0;
    }

    get approvalGroup() {
        // Edit mode
        return this.args.approvalGroup;
    }

    get selectedMemberIds() {
        return this.groupsSelected.flatMap(group =>
            group.members ? group.members.filter(member => member.selected).map(member => member.id) : []
        );
    }

    get moduleApprovalOptions() {
        return MODULE_SELECT_APPROVERS[this.args.moduleName];
    }

	get hasMultipleModuleApprovalParents() {
		return (this.moduleApprovalOptions?.length ?? 0) > 1;
	}

	get apiUrls() {
		return {
			...API_URLS,
			...(this.args.apiOverrides?.urls || {}),
		};
	}

	get apiParams() {
		const pluralModuleName = pluralize(this.args.moduleName);
		return {
			moduleName: pluralModuleName,
			module: pluralModuleName,
			itemId: this.args.model.displayId,
			groupId: this.approvalGroup?.id,
			item_id: this.args.model.displayId,
			...(this.args.apiOverrides?.params || {}),
		};
	}

    get allowCancelAction() {
        return this.args.hasCancelApprovalPermission();
    }

    createApprovalModelSchema() {
        this.formModel = this.store.createRecord('approval');
        this.formModel.approvalType = APPROVAL_ID_BY_TYPE['everyone']; // 'Everyone' is default option for new approval group create
        this.setValidationSchema();
    }

    setEditForm() {
        this.formModel.approvalGroupName = this.approvalGroup.name;
        this.formModel.approvalType = this.approvalGroup.approval_type;

        const REQUESTED_STATUS = APPROVAL_ID_BY_KEY['requested'];
        // Only approvals that are in requested status will be shown as "Existing approvers"
        this.existingApprovalsGroup = this.approvalGroup.approvals.filter(({ status }) => status.id === REQUESTED_STATUS);
    }

    setValidationSchema() {
        this.formSchema?.fields.forEach((item) => {
            this.validationsJson[item.name] = CREATE_GROUP_FORM_FIELD_VALIDATORS[item.name];
        });

        let validations = buildValidations(this.validationsJson);
        this.formModel?.reopen(validations);
    }

    // To fetch approval template for create form.
    @(task(function* () {
        const workspaceId = this.model.workspaceId || this.currentAccount.currentWorkspaceId;
        const url = this.intl.formatMessage(API_URLS.EMAIL_TEMPLATE[this.args.moduleName], { workspaceId, lang: this.currentUser.locale });
        yield this.fetch.request(url, { method: 'GET' }).then((resp) => {
            this.formModel.emailContent = resp?.email_template?.body ?? '';
        }).catch(() => { });
    }).drop()) fetchApprovalTemplate;

    @action
    onFormFieldChange(model, prop, value) {
        if (prop === APPROVAL_TYPE) {
            // To convert type - number string into number.
            set(model, prop, parseInt(value));
        } else {
            set(model, prop, value);
        }
    }

    @(task(function* (model, submitEvent) {
        submitEvent.preventDefault?.(); // Prevent default form submission on Enter key press
        if (model.emailContent && model.emailContent.string === '') {
            // Checking if editor is empty
            model.emailContent = '';
        }
        const { validations } = yield model.validate();
        if (!validations.isValid || this.submitDisabled) {
            return;
        }

        const approvalGroupModel = {
            name: model.approvalGroupName,
            approval_type: model.approvalType,
            email_content: model.emailContent?.string || model.emailContent,
            notified_to: [...new Set(this.selectedMemberIds)]
        };

        let url, requestBody, requestMethod, successMessage;
        if (this.approvalGroup) {
            // Editing an existing an approval group
            url = buildUrl(this.apiUrls.GROUP_UPDATE, this.apiParams);
            requestBody = approvalGroupModel;
            requestMethod = 'PUT';
            successMessage = 'fs.common.approval.group_updated';
        } else {
            // Creating a new approval group
            url = buildUrl(this.apiUrls.GROUP_CREATE, this.apiParams);
            requestBody = { approval_groups: [approvalGroupModel] };
            requestMethod = 'POST';
            successMessage = 'fs.common.approval.group_created';
        }
        yield this.fetch.request(url, {
            method: requestMethod,
            body: requestBody
        }).then((resp) => {
            this.flashMessages.success(this.intl.t(successMessage));
            this.args.checkAndUpdateApprovalStatus(resp.approval_chain.approval_status);
            this.args.updateApprovalGroupList(resp.approval_chain);
            this.args.toggleCreateGroupModal(false);
        }).catch((error) => {
            const err = error?.errors?.[0];
            if (err?.code === 'invalid_value') {
                const errorMessage = CREATE_GROUP_FORM_ERROR_MESSAGES[err.field];
                if (errorMessage) {
                    this.flashMessages.danger(this.intl.t(errorMessage));
                } else {
                    this.flashMessages.danger(err.message)
                }
            } else {
                this.handleError();
            }
        });
    }).drop()) handleSubmit;

    @(task(function* () {
        const hasOption = (id) => this.moduleApprovalOptions.some(option => option.id === id);
        // Check if the current module has the specified options (CAB, OWNERS, AGENT_GROUPS, REQUESTER_GROUPS) and conditionally fetch data. 
        // If an option is not needed for the module, resolve the promise with `null` to maintain a consistent promise array for `Promise.all`.
        const fetchPromises = [
            hasOption(SELECT_APPROVERS_OPTION.CAB) ? this.fetchGroup(API_URLS.CABS_FETCH_URL) : Promise.resolve(null),
            hasOption(SELECT_APPROVERS_OPTION.OWNERS) ? this.fetchGroup(API_URLS.OWNERS_FETCH_URL) : Promise.resolve(null),
            hasOption(SELECT_APPROVERS_OPTION.AGENT_GROUPS) ? Promise.resolve(this.store.peekAll('group').toArray()) : Promise.resolve(null),
            hasOption(SELECT_APPROVERS_OPTION.REQUESTER_GROUPS) ? this.fetchGroup(API_URLS.REQUESTER_GROUPS_FETCH_URL) : Promise.resolve(null),
        ];

        let [cabResult, ownersResult, agentsResult, requesterResult] = yield Promise.all(fetchPromises);

        let optionsMap = {
            cab: cabResult?.cabs,
            owners: ownersResult?.approval_agents,
            agentGroups: agentsResult?.map(agentGroup => ({ id: agentGroup.id, ...agentGroup.toJSON() })),
            requesterGroups: requesterResult?.requester_groups
        };

        this.options = [];
        this.moduleApprovalOptions.forEach(parentOption => {
            const opts = optionsMap[parentOption.id] || [];
            // Set options for the multiselect
            this.options.push({
                id: parentOption.id,
                groupName: parentOption.label,
                options: opts.map(item => ({ ...item, parent: parentOption.id }))
            });
        });
    }).drop()) setInitialOptions;

    @action
    removeSelectedGroup(group) {
        const { parent, id } = group;

        // Filter out groups where parent matches and id matches (or id is undefined - users and service owners)
        this.groupsSelected = this.groupsSelected.filter(existingGroup => {
            return !(existingGroup.parent === parent && (id === undefined || existingGroup.id === id));
        });
    }

    @action
    addApprover(parent, item, members) {
        switch (parent) {
            // Groups
            case SELECT_APPROVERS_OPTION.CAB:
            case SELECT_APPROVERS_OPTION.AGENT_GROUPS:
            case SELECT_APPROVERS_OPTION.REQUESTER_GROUPS:
                this.addGroupMembers.perform(item, parent);
                break;
            // Individuals
            case SELECT_APPROVERS_OPTION.OWNERS:
            case SELECT_APPROVERS_OPTION.USERS:
                this.addIndividualMembers(item, parent, members);
                break;
        }
    }

    async fetchGroup(groupUrl) {
        if (groupUrl === API_URLS.OWNERS_FETCH_URL) {
            groupUrl = this.intl.formatMessage(groupUrl, { moduleName: pluralize(this.args.moduleName), changeId: this.args.model.displayId });
        }
        
        // Add MSP query params for requester groups if needed
        if (groupUrl === API_URLS.REQUESTER_GROUPS_FETCH_URL) {
            const autoCompleteParams = this.getRequesterGroupsAutoCompleteParams();
            if (autoCompleteParams) {
                const queryParams = new URLSearchParams(autoCompleteParams).toString();
                groupUrl = `${groupUrl}?${queryParams}`;
            }
        }
        
        let list = []
        try {
            list = await this.fetch.request(groupUrl);
        } catch {
            this.handleError();
        }
        return list;
    }

    @extendForMSP(EXTENSION_TYPE.PARENT)
    getRequesterGroupsAutoCompleteParams() {
        // This method can be overridden in MSP component
        return null;
    }

    @(task(function* (item, parent, page = 1) {
        let fetchMembersUrl = '';
        switch (parent) {
            case SELECT_APPROVERS_OPTION.CAB:
                fetchMembersUrl = this.intl.formatMessage(API_URLS.CAB_MEMBERS_FETCH_URL, { moduleName: pluralize(this.args.moduleName), changeId: this.args.model.displayId, cabId: item.id });
                break;
            case SELECT_APPROVERS_OPTION.AGENT_GROUPS:
                fetchMembersUrl = this.intl.formatMessage(API_URLS.AGENT_GROUP_MEMBERS_FETCH_URL, { moduleName: pluralize(this.args.moduleName), itemId: this.args.model.displayId, groupId: item.id, page, perPage: GROUP_PAGE_SIZE });
                break;
            case SELECT_APPROVERS_OPTION.REQUESTER_GROUPS:
                fetchMembersUrl = this.intl.formatMessage(API_URLS.REQUESTER_GROUP_MEMBERS_FETCH_URL, { moduleName: pluralize(this.args.moduleName), itemId: this.args.model.displayId, requesterGroupId: item.id, page, perPage: GROUP_PAGE_SIZE });
                break;
        }
        yield this.fetch.request(fetchMembersUrl).then((resp) => {
            let members = resp.approval_agents || resp.approval_users;
            if (!members?.length && page === 1) {
                this.flashMessages.warning(htmlSafe(this.intl.t(N0_MEMBERS_GROUP_WARNING[parent], { name: item.name })));
                return;
            }
            members = members.map(member => ({ ...member, selected: false })); // For checkbox: by default unselected
            if (parent === SELECT_APPROVERS_OPTION.AGENT_GROUPS || parent === SELECT_APPROVERS_OPTION.REQUESTER_GROUPS) {
                // Handling for paginated endpoints
                const meta = resp.meta;
                item.currentPage = meta.page;
                item.hasNext = meta.count > (meta.page * meta.per_page);
            }
            if (page > 1) {
                // Already added group, new members fetched through pagination
                const group = this.groupsSelected.find(group => group.parent === parent && group.id === item.id);
                setProperties(group, {
                    members: [...item.members, ...members],
                    currentPage: item.currentPage,
                    hasNext: item.hasNext
                });
                this.updateSelectionStates(group);
            } else {
                this.groupsSelected = [...this.groupsSelected, { ...item, members }];
                this.updateSelectionStates(this.groupsSelected[this.groupsSelected.length - 1]);
            }
        }).catch(this.handleError);
    }).drop()) addGroupMembers;

    @(task(function* (item, parent) {
        yield this.addGroupMembers.perform(item, parent, item.currentPage + 1)
    }).drop()) fetchNextGroupMembers;

    @action
    addIndividualMembers(item, groupId, members) {
        // If agent/req is selected from the Users, automatically check the corresponding checkbox
        // For service owners, checkbox: by default unselected
        members = members.map(member => ({
            ...member,
            selected: item === SELECT_APPROVERS_OPTION.USERS
        }));
        const group = this.groupsSelected.find(item => item.parent === groupId);
        if (group) {
            // New users added
            set(group, 'members', [...group.members, ...members]);
            this.updateSelectionStates(group);
        } else {
            // Users first time done button click AND Owners option clicked
            const groupLabel = this.moduleApprovalOptions.find(option => option.id === groupId).label;
            const newGroup = {
                name: this.intl.t(groupLabel),
                parent: groupId,
                members: [...members]
            };
            this.groupsSelected = [...this.groupsSelected, newGroup];
            this.updateSelectionStates(this.groupsSelected[this.groupsSelected.length - 1]);
        }
    }

    @action
    cancelApproval(index, showConfirmation) {
        this.cancelApprovalIndex = index;
        this.showCancelApprovalConfirmation = showConfirmation;
    }

    @(task(function* () {
        this.showCancelApprovalConfirmation = false;
        const approval = this.existingApprovalsGroup[this.cancelApprovalIndex];
        let url = buildUrl(this.apiUrls.CANCEL, {
					...this.apiParams,
					id: approval.id,
				});
        yield this.fetch.request(url, { method: 'PUT' }).then((resp) => {
            this.flashMessages.success(this.intl.t('fs.common.approval.cancel_approval_success'));
            this.existingApprovalsGroup.splice(this.cancelApprovalIndex, 1);
            this.existingApprovalsGroup = [...this.existingApprovalsGroup];
            this.args.checkAndUpdateApprovalStatus(resp.approval_chain.approval_status);
            this.args.updateApprovalGroupList(resp.approval_chain);
            if (this.existingApprovalsGroup.length) {
                this.onApprovalCancelled();
            } else {
                // If there are no more existing approvers, we can close the modal.
                this.args.toggleCreateGroupModal(false);
            }
        }).catch(this.handleError);
    }).drop()) cancelApprovalAction;

    @action
    onCheckboxSelect(groupIndex, member) {
        member.selected = !member.selected;
        this.updateSelectionStates(this.groupsSelected[groupIndex]);
    }

    @action
    onSelectAll(groupIndex, event) {
        const isSelected = event.target.checked;
        const group = this.groupsSelected[groupIndex];
        let updatedMembers = [];

        if (isSelected && GROUP_OPTIONS.includes(group.parent)) {
            updatedMembers = group.members.map((member, index) => {
                return { ...member, selected: index < 30 ? true : false };
            });
        } else {
            updatedMembers = group.members.map(member => {
                return { ...member, selected: isSelected };
            });
        }
        set(group, 'members', [...updatedMembers]);
        this.updateSelectionStates(group);
    }

    @action
    updateSelectionStates(group) {
        if (this.existingApprovalsGroup.length) {
            this.markExistingApprovers(group);
        }

        const selectedCount = group.members.filter(m => m.selected).length;
        const isAgentOrRequesterGroup = GROUP_OPTIONS.includes(group.parent);
        const MAX_SELECTED_COUNT = isAgentOrRequesterGroup ? 30 : group.members.length; // Maximum allowed selected members

        if(isAgentOrRequesterGroup) {
            group.members.forEach((member) => {
                set(member, 'disabledSelection', selectedCount >= MAX_SELECTED_COUNT && !member.selected);
            });
        }

        setProperties(group, {
            allSelected: selectedCount === MAX_SELECTED_COUNT,
            indeterminate: selectedCount > 0 && selectedCount < MAX_SELECTED_COUNT, // If some selected but not all (someSelected && !allSelected)
            selectedCount,
            selectedCountLimitCrossed: isAgentOrRequesterGroup && selectedCount === 30
        });

        this.groupsSelected = [...this.groupsSelected];
    }

    @action
    onApprovalCancelled() {
        // If an existing approver is cancelled, iterate over the selected to enable selection for the removed approver.
        this.groupsSelected.forEach(group => {
            this.updateSelectionStates(group);
        });
    }

    /**
     * Edit Approval Group: While adding a user who is already part of the approval group,
     * the user should appear with the checkbox selected and disabled.
     * This ensures the agent knows that the user is already part of the group.
     */
    @action
    markExistingApprovers(group) {
        const existingApprovalIds = this.existingApprovalsGroup.map(approval => approval.member_id);

        group.members.forEach(member => {
            if (existingApprovalIds.includes(member.id)) {
                // Selection is disabled if the member is an existing approver but shown as selected.
                member.existingApprover = true;
                member.selected = true;
            } else if (member.existingApprover) {
                // Handles the case where an existing approver is removed.
                member.existingApprover = false;
                member.selected = false;
            }
        });
    }

    @action
    handleError() {
        this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
    }
}