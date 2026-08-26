import Component from '@glimmer/component';

import { action } from '@ember/object';
import { isEmpty } from '@ember/utils';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { tableHeadersBuilder } from 'freshservice/utils/ember-table-utils';
import { LEARN_MORE_LINK } from 'freshservice/constants/admin/assignment-policies';
import { SKILL_FILTER_OPTIONS, MIN_SEARCH_LENGTH, getAgentSkillsTableHeaders, AGENT_SKILLS_TABLE_CONFIG } from 'freshservice/constants/admin/manage-skills';

export default class AdminManageSkillsAgentSkillsListComponent extends Component {
    @service intl;
    @service flashMessages;
    @service manageSkills;
    @service currentUser;
    @service currentAccount;

    skillFilterOptions = SKILL_FILTER_OPTIONS;
    learnMoreLink = LEARN_MORE_LINK;

    @tracked currentFilter;
    @tracked currentPage = 1;
    @tracked perPage = AGENT_SKILLS_TABLE_CONFIG.PER_PAGE;
    @tracked searchTerm = '';
    @tracked searchMinLength = MIN_SEARCH_LENGTH;
    @tracked paginationMeta;
    @tracked agentSkills = [];
    @tracked bulkSelectedAgentSkills = [];
    @tracked hasLoadedOnce = false;
    @tracked hasSearched = false;
    @tracked _cachedSearchTerm;

    get permissions() {
        return {
            canEdit: this.currentUser.hasAbility('manage_agent_skills', this.currentAccount.currentWorkspaceId)
        }
    }

    get headers() {
        return getAgentSkillsTableHeaders(this.permissions).map(header => {
            return {
                ...header,
                label: header.label ? this.intl.t(header.label) : ''
            };
        });
    }

    get columns() {
        const tableColumns = tableHeadersBuilder({
            headers: this.headers,
            tableConfig: AGENT_SKILLS_TABLE_CONFIG,
            checkboxColumn: this.permissions.canEdit && AGENT_SKILLS_TABLE_CONFIG.DEFAULT_CHECKBOX_COLUMN,
            fixedColsDragHandleColumn: AGENT_SKILLS_TABLE_CONFIG.FIXED_COLS_DRAG_HANDLE_COLUMN,
        });
        return tableColumns;
    }

    get config() {
        return {
            selectedAgent: this.args.agent,
            permissions: this.permissions,
            showConfirmDissociateModal: this.args.showConfirmDissociateModal,
            showConfirmSkillEnableModal: this.args.showConfirmSkillEnableModal,
            listParentContainer: this.args.listParentContainer,
            refreshList: this.refreshList,
            flashMessageHandler: this.flashMessageHandler
        };
    }

    get yieldApi() {
        return {
            refreshList: this.refreshList
        }
    }

    get isAgentSkillsEmpty() {
        return this.agentSkills.length === 0;
    }

    get fetchAgentSkillsParams() {
        const queryParams = {
            page: this.currentPage,
            agent_id: this.args.agent.id
        };

        if(this.currentFilter.value !== 'all') {
            queryParams['filter'] = this.currentFilter.value;
        }

        if (this.searchTerm) {
            queryParams['search'] = this.searchTerm;
        }

        return queryParams;
    }

    get bulkRowSelected() {
        return this.bulkSelectedAgentSkills.length > 0;
    }

    get isLoadingFirstTime() {
        return this.fetchAgentSkills.isRunning && !this.hasLoadedOnce;
    }

    get isDataLoading() {
        return this.fetchAgentSkills.isRunning && this.hasLoadedOnce;
    }

    get hideSearchBox() {
        return this.isLoadingFirstTime || (this.paginationMeta?.count === 0 && !this.hasSearched) || this.bulkRowSelected;
    }

    get hasSystemSkill() {
        return this.bulkSelectedAgentSkills.some((skill) => skill.associated_by_system);
    }

    get hasNonDissociableSkill() {
        return this.bulkSelectedAgentSkills.some((skill) => !skill.can_be_disassociated);
    }

    get isBulkDissociateButtonDisabled() {
        return this.hasSystemSkill || this.hasNonDissociableSkill;
    }

    get isBulkEnableButtonDisabled() {
        return this.bulkSelectedAgentSkills.every(skill => skill.enable);
    }

    get isBulkDisableButtonDisabled() {
        return this.bulkSelectedAgentSkills.every(skill => !skill.enable);
    }

    get isEmptyStateEnable() {
        return !this.fetchAgentSkills.isRunning && this.isAgentSkillsEmpty
    }

    get isAllFilter() {
        return this.currentFilter?.value === 'all';
    }

    get tooltipSide() {
        return this.currentUser.isRtl ? 'bottom-end' : 'bottom-start'
    }

    constructor() {
        super(...arguments);
        this.currentFilter = this.skillFilterOptions[0];
        this.args.registerListApi?.(this.yieldApi);
        this.fetchAgentSkills.perform();
    }

    // task to fetch selected agent skills
    @task(function* () {
        try {
            let response = yield this.manageSkills.fetchAgentSkills(this.fetchAgentSkillsParams);

            // if the agent skills is empty and not the first page, move the currentPage previous
            if(response.skills.length === 0 && this.currentPage > 1) {
                this.currentPage -= 1;
                this.fetchAgentSkills.perform();
                return;
            }

            this.paginationMeta = response.meta;
            this.agentSkills = response.skills;
        } catch {
            this.agentSkills = [];
            this.paginationMeta = { count: 0 };
            this.flashMessageHandler('danger', this.intl.t('fs.errors.something_went_wrong'));
        } finally {
            const showAssociateBtn = this.agentSkills.length > 0 || !this.isAllFilter || this.hasSearched;
            this.args.showTopAssociateBtn?.(showAssociateBtn);
            this.hasLoadedOnce = true; // make the flag true
        }
    }).restartable() fetchAgentSkills;

    // task to disable skills
    @task(function* (skills) {
        try {
            const updatedSkills = skills.map(skill => ({
                agent_id: this.args.agent.id,
                skill_id: skill.id,
            }));
            const response = yield this.manageSkills.disableAgentSkills(updatedSkills);
            const successMessage = this.intl.t('fs.assignment_policies.manage_skills.disable_skills.bulk_success', { count: response.successful_count });
            this.flashMessageHandler('success', successMessage);
            this.refreshList();
        } catch {
            this.flashMessageHandler('danger', this.intl.t('fs.errors.something_went_wrong'));
        }
    }).restartable() disableSkills;

    @action
    doFilter(selectedFilterOption, dropdown) {
        // update current filter and refetch agent skills only, when current filter is changed
        if (selectedFilterOption.value !== this.currentFilter.value) {
            this.currentPage = 1;
            this.currentFilter = selectedFilterOption;
            this.fetchAgentSkills.perform();
        }
        dropdown.actions.close();
    }

    @action
    doSearch() {
        if(this._cachedSearchTerm !== this.searchTerm) {
            this.currentPage = 1;
            this.hasSearched = true;
            this._cachedSearchTerm = this.searchTerm;
            this.fetchAgentSkills.perform();
        }
    }

    @action
    onInvalidLength(searchTerm) {
        if (isEmpty(searchTerm)) {
            this.searchTerm = '';
            this.hasSearched = false;
            this.doSearch();
        }
    }

    @action
    onPageChange({ page }) {
        this.currentPage = page;
        this.fetchAgentSkills.perform();
    }

    @action
    onRowSelection(selectedRows) {
        this.bulkSelectedAgentSkills = selectedRows;
    }

    @action
    onBulkDissociate() {
        // only proceed if the bulk dissociate button is not disabled
        if(!this.isBulkDissociateButtonDisabled) {
            this.args.showConfirmDissociateModal?.({ skills: this.bulkSelectedAgentSkills, listApi: this.config });
        }
    }

    @action
    refreshList() {
        this.bulkSelectedAgentSkills = [];
        this.fetchAgentSkills.perform();
    }

    @action
    async onBulkDisable(skills) {
        // only proceed if the bulk disable button is not disabled
        if(!this.isBulkDisableButtonDisabled) {
            this.disableSkills.perform(skills);
        }
    }

    @action
    onBulkEnable() {
        // only proceed if the bulk enable button is not disabled
        if(!this.isBulkEnableButtonDisabled) {
            this.args.showConfirmSkillEnableModal?.({
                skills: this.bulkSelectedAgentSkills,
                isInlineAction: false,
                listApi: this.config
            });
        }
    }

    @action
    flashMessageHandler(type, message) {
        if(this.args.flashMessageHandler) {
            this.args.flashMessageHandler(type, message);
        }
        else {
            this.flashMessages[type](message);
        }
    }
}
