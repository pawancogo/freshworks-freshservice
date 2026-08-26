import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { debounce } from '@ember/runloop';
import { pluralize } from 'ember-inflector';
import {
    DEBOUNCE_TIMEOUT, SEARCH_TERM_MIN_LENGTH
} from 'freshservice/constants/triggers/form';
import { SELECT_APPROVERS_OPTION, API_URLS } from 'freshservice/constants/common/approvals';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';
import { buildUrl } from 'freshservice/utils/common';

export default class ApprovalCreateApprovalsDropdownComponent extends Component {
    @service intl;
    @service fetch;

    @tracked searchText = '';
    @tracked parentOptionSelected = null;
    @tracked filteredOptions = [];
    @tracked selectedUsers = [];

    SEARCH_TERM_MIN_LENGTH = SEARCH_TERM_MIN_LENGTH;

	constructor() {
		super(...arguments);
		if (!this.hasMultipleModuleApprovalParents) {
			this.parentOptionSelected = this.args.parentOptions?.[0] ?? null;
		}
	}

    get childOptionsToSelect() {
        const currentSelections = this.args.groupsSelected;
        const parent = this.parentOptionSelected.id;

        // Removing selected options from filteredOptions
        switch (parent) {
            // Groups
            case SELECT_APPROVERS_OPTION.CAB:
            case SELECT_APPROVERS_OPTION.AGENT_GROUPS:
            case SELECT_APPROVERS_OPTION.REQUESTER_GROUPS: {
                return this.filteredOptions.filter(option =>
                    !currentSelections.some(
                        group => group.id === option.id && group.parent === option.parent
                    )
                );
            }
            // Individuals
            case SELECT_APPROVERS_OPTION.OWNERS:
            case SELECT_APPROVERS_OPTION.USERS: {
                const selectedIds = [
                    ...(currentSelections.find(group => group.parent === parent)?.members || []).map(member => member.id),
                    ...(parent === SELECT_APPROVERS_OPTION.USERS ? this.selectedUsers.map(user => user.id) : [])
                ];
                return this.filteredOptions.filter(option =>
                    !selectedIds.includes(option.id)
                );
            }
            default:
                return [];
        }
    }

    get isOwnerGroupEmpty() {
        return !this.args.options.some(group => group.id === 'owners' && group.options?.length > 0);
    }

    get isOwnerGroupNotSelected() {
        return !this.args.groupsSelected || !this.args.groupsSelected?.some(group => group.parent === 'owners');
    }

    get disableUserSubmit() {
        return this.selectedUsers.length === 0;
    }

    get hasMultipleModuleApprovalParents() {
        return (this.args.parentOptions?.length ?? 0) > 1;
    }

	get apiUrls() {
		return {
			...API_URLS,
			...(this.args.apiOverrides?.urls || {}),
		};
	}

	get apiParams() {
		return {
			moduleName: pluralize(this.args.moduleName),
			...(this.args.apiOverrides?.params || {}),
		};
	}

	get responseConfig() {
		return {
				userListPath: 'results',
				...(this.args.apiOverrides?.responseConfig || {}),
		};
	}

    @action
    setFocus(element) {
        element.querySelector('input')?.focus();
    }

    @action
    onParentOptionSelect(option) {
        this.searchText = '';
        this.selectedUsers = [];
        this.updateParentOption(option);
    }

    @action
    updateSearchText(event) {
        if (this.parentOptionSelected.id === SELECT_APPROVERS_OPTION.USERS) {
            this.searchText = event;
        } else {
            this.searchText = event.target.value;
        }
        this.performSearch(this.searchText);
    }

    @action
    onUserSelectionChange(users) {
        this.selectedUsers = [...users];
    }

    @action
    onUserSelectionDone(parent, dropdown) {
        this.args.onApproverSelect(SELECT_APPROVERS_OPTION.USERS, parent, [...this.selectedUsers]);
        this.closeDropdown(dropdown);
    }

    @action
    onOptionSelect(parent, dropdown, option) {
        if (parent == SELECT_APPROVERS_OPTION.USERS) {
            // For Users, it is a multi-select dropdown
            this.selectedUsers = [...this.selectedUsers, option];
            this.searchText = '';
            this.filteredOptions = [];
            this.setFocus(document.querySelector('.approvers-dropdown .user-search'));
            return;
        } else if (parent == SELECT_APPROVERS_OPTION.OWNERS) {
            let ownersGroup = this.args.options.find((group) => group.id === option.id)
            let members = ownersGroup.options;
            this.args.onApproverSelect(SELECT_APPROVERS_OPTION.OWNERS, parent, members);
        } else {
            this.args.onApproverSelect(parent, option);
        }
        this.closeDropdown(dropdown);
    }

    @action
    updateParentOption(option) {
        this.parentOptionSelected = option;
        if (option) {
            this.filteredOptions = [];
            if (this.parentOptionSelected.id !== SELECT_APPROVERS_OPTION.USERS) {
                // For users - it's an autocomplete, we fetch options dynamically
                const selectedGroup = (this.args.options || []).find((group) => group.id === this.parentOptionSelected.id) || {};
                this.filteredOptions = selectedGroup.options;
            }
        }
    }

    @action
    performSearch(searchText = '') {
        if (this.parentOptionSelected.id === SELECT_APPROVERS_OPTION.USERS) {
            this.onUserSearch(searchText);
        } else {
            const selectedGroup = (this.args.options || []).find((group) => group.id === this.parentOptionSelected.id) || {};
            const options = selectedGroup.options || [];
            this.filteredOptions = options.filter((opt) => opt.name.toLowerCase().includes(searchText.toLowerCase()));
        }
    }

    @action
    async onUserSearch(searchText) {
        if (searchText.length < SEARCH_TERM_MIN_LENGTH) {
            this.filteredOptions = [];
            return;
        }
        debounce(this, this.fetchUsers, searchText, DEBOUNCE_TIMEOUT);
    }

  @action
	async fetchUsers(searchText) {
		const url = buildUrl(this.apiUrls.USERS_FETCH_URL, this.apiParams);
		const queryParams = new URLSearchParams({ q: searchText });
        const autoCompleteParams = this.requesterAutoCompleteParams();
        if (autoCompleteParams) {
            Object.keys(autoCompleteParams).forEach(key => {
                queryParams.set(key, autoCompleteParams[key]);
            });
        }
		const users = await this.fetch.request(`${url}?${queryParams.toString()}`);
		const userLists = users[this.responseConfig.userListPath];
		const userOptions = userLists?.map((item) => ({
			...item,
			name: item.value,
			parent: SELECT_APPROVERS_OPTION.USERS,
		}));
		this.filteredOptions = userOptions;
	}

    @extendForMSP(EXTENSION_TYPE.PARENT)
    requesterAutoCompleteParams() {
        // This method can be overridden in MSP component
        return null;
    }

    @action
    closeDropdown(dropdown) {
			dropdown.actions.close();
			// reset selection when dropdown is closed
			if (!this.hasMultipleModuleApprovalParents) {
				this.searchText = '';
				this.selectedUsers = [];
			} else {
				this.updateParentOption(null);
			}
    }
}