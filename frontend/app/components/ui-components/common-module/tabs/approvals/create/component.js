import Component from '@glimmer/component';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
//eslint-disable-next-line
import { set, action, computed } from '@ember/object';
import { buildValidations } from 'ember-cp-validations';
import { sendEvent } from '@ember/object/events';
import { run } from '@ember/runloop';

import { focusOnErrorField } from 'freshservice/utils/form-field-utils/common';
import translatePaths from 'freshservice/utils/translate-path-value';
import {
    API_URLS,
    APPROVERS,
    APPROVAL_TYPE,
    APPROVALS_FORM,
    APPROVAL_ID_BY_KEY,
    CREATE_FORM_FIELD_VALIDATORS,
    REQUESTER_URL } from 'freshservice/constants/common/approvals';
import { DETAIL_PAGE_FROALA_EDITOR_IDS } from 'freshservice/constants/tickets/details';
import { executeBROnApprovalStatusChange } from 'freshservice/utils/ticket-details-util';

const TOASTR_TIMEOUT = 30000;
export default class EntityDetailsApprovalsCreateComponent extends Component {
    @service intl;
    @service store;
    @service fetch;
    @service currentUser;
    @service flashMessages;
    @service currentAccount;

    @tracked formModel;
    @tracked formSchema;
    @tracked departmentHead;
    @tracked validationsJson = {};
    @tracked approvalTemplate = "";
    @tracked headUserAdded = false;

    constructor() {
        super(...arguments);

        // Frame schema and translate keys
        this.formSchema = Object.assign({}, APPROVALS_FORM);
        translatePaths(this.formSchema, this.intl);

        // Local model for form submission and frame validations for approval model
        this.createApprovalModelSchema();

        // Hide or show approval type field based on level
        this.updateApprovalTypeField();

        // block current user if block self approval applicable
        let reqSearchUrl = this.blockSelfApprovals ? `${REQUESTER_URL}?user_id=${this.currentUser.userId}` : REQUESTER_URL;
        this.updateFormSchemaField(APPROVERS, 'link', reqSearchUrl);

        // Fetch department head details if model has department
        if(this.model.departmentId) {
            this.fetchDepartment.perform();
        }

        // Fetch approval template for the email content
        this.fetchApprovalTemplate.perform();
    }

    get model() {
        return this.args.model;
    }

    get modelType() {
        return this.args.modelType;
    }

    // Retricts current user from adding self as approver for the item.
    get blockSelfApprovals() {
        return !(this.currentUser.hasAbility("view_admin") && this.currentUser.hasAbility("admin_tasks")) && this.currentAccount.hasTempFeature("block_self_approvals");
    }

    //eslint-disable-next-line
    @computed('fetchApprovalTemplate.isRunning', 'fetchDepartment.isRunning', 'fetchDeptHeadUser.isRunning')
    get showCreateForm() {
        return (!this.fetchApprovalTemplate.isRunning &&
            (!this.model.departmentId ||
                (this.model.departmentId && !this.fetchDepartment.isRunning && !this.fetchDeptHeadUser.isRunning &&
                    (!this.departmentHead || (this.departmentHead && this.headUserAdded)))));
    }

    createApprovalModelSchema() {
        this.formModel = this.store.createRecord('approval', {
            approvalType: this.args.approvalType
        });
        this.setValidationSchema();
    }

    setValidationSchema() {
        this.formSchema?.fields.forEach((item) => {
            this.validationsJson[item.name] = CREATE_FORM_FIELD_VALIDATORS[item.name];
        });

        let validations = buildValidations(this.validationsJson);
        this.formModel?.reopen(validations);
    }

    // To fetch department of model
    @(task(function* () {
        let dept = yield this.store.peekRecord('department', this.model.departmentId);
        if (dept) {
            this.fetchDeptHeadUser.perform(dept);
        } else {
            yield this.store.findRecord('department', this.model.departmentId).then((dept) => {
                this.fetchDeptHeadUser.perform(dept);
            });
        }
    }).drop()) fetchDepartment;

    // To fetch department
    @(task(function* (dept) {
        yield dept?.fetchHeadUser().then((resp) => {
            this.departmentHead = resp?.head;
            if(this.departmentHead) {
                this.formModel.approvers = [{
                    id: this.departmentHead.id,
                    value: this.departmentHead.name,
                    email: this.departmentHead.email,
                    details: `${this.departmentHead.name} <${this.departmentHead.email}>`
                }];
            }
            this.headUserAdded = true;
        }).catch(() => {});
    }).drop()) fetchDeptHeadUser;

    // To fetch approval template for create form.
    @(task(function* () {
        let url = API_URLS.TEMPLATE;
        if(this.currentAccount.isMultiWorkspaceMode) {
            url+=`?workspace_id=${this.model.workspaceId}`
        }
        yield this.fetch.request(url, { method: 'GET' }).then((resp) => {
            if(resp) {
                this.approvalTemplate = resp;
                this.formModel.emailContent = this.approvalTemplate;
            }
        }).catch(() => {});
    }).drop()) fetchApprovalTemplate;

    // hide/show Approval Type field based on current approval level
    updateApprovalTypeField() {
        let approvals = this.store.peekAll('approval').filterBy(`${this.args.moduleName}Id`, this.model.displayId);
        let lastLevel = approvals.reduce((res, obj) => {
            if(obj.levelId === this.args.triggerableApprovalLevel) {
                res.push(obj);
            }
            return res;
        }, []);

        if(lastLevel.length === 0) {
            this.newApprovalLevel = true;
        } else {
            lastLevel = lastLevel.filter((approval) => approval.status?.id !== APPROVAL_ID_BY_KEY['cancelled']);
            if(lastLevel.length)
                this.newApprovalLevel = false;
            else
                this.newApprovalLevel = true;
        }

        // Hide Type field if its going to be new approval level
        if(this.newApprovalLevel) {
            this.updateFormSchemaField(APPROVAL_TYPE, 'hidden', true);
        }
    }

    // Updates form field
    updateFormSchemaField(fieldName, key, value) {
        const field = this.formSchema.fields.find(({name}) => name === fieldName);
        set(field, key, value);
    }

    // To handle create form's submit.
    @(task (function * (model) {
        let froalaEditorElementById = document.getElementById(DETAIL_PAGE_FROALA_EDITOR_IDS["APPROVAL"]);
		sendEvent(froalaEditorElementById, 'wrapFont');
        // To nullify textarea field's value case
        if(model.emailContent && model.emailContent.string === '') {
            model.emailContent = '';
        }

        let { validations } = yield model.validate();
        if(validations.isValid) {
            let approverIds = [... new Set(model.approvers.map(user => user.id))];
            yield this.model.requestApproval({
                "approval_type": model.approvalType,
                "email_content": model.emailContent?.string || model.emailContent || this.approvalTemplate,
                "notified_to": approverIds
            }).then((resp) => {
                let approvals = resp?.approvals;
                if(approvals?.length > 0) {
                    this.store.pushPayload({ approvals: approvals });
                    // Trigger call parent to update list view.
                    let type = model.approvalType
                    this.formModel.unloadRecord();
                    this.args.updateList(type);
                } else {
                    this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'), { timeout: TOASTR_TIMEOUT });
                }
                this.afterSave();
            }).catch(() => {
                this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'), { timeout: TOASTR_TIMEOUT });
            });
        } else {
            run.later(() => focusOnErrorField());
        }
    }).drop()) handleSubmit;

    afterSave() {
        this.headUserAdded = false;
        this.args.toggleCreateModal();

        executeBROnApprovalStatusChange(this.model);
        
        this.flashMessages.success(this.intl.t('fs.tickets.approvals.sent'), { timeout: TOASTR_TIMEOUT });
    }

    get submitDisabled() {
        return !this.formModel?.hasDirtyAttributes;
    }

    @action
    onFieldChange(model, prop, value) {
        // To convert type - number string into number.
        if(prop === APPROVAL_TYPE) {
            set(model, prop, parseInt(value));
        } else if(prop === APPROVERS) {
            set(model, prop, value);
            // Enable Type field if approvers selected is > 1, else apply based on current level
            if(this.formModel.approvers?.length > 1) {
                this.updateFormSchemaField(APPROVAL_TYPE, 'hidden', false);
            }
            else if(this.formModel.approvers?.length === 1) {
                this.updateFormSchemaField(APPROVAL_TYPE, 'hidden', this.newApprovalLevel);
            }
        } else {
            set(model, prop, value);
        }
    }

    @action
    closeAction() {
        this.formModel?.unloadRecord();
        this.headUserAdded = false;
    }
}