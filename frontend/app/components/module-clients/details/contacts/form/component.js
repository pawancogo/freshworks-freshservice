import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import ENV from 'freshservice/config/environment';
import { COMMON_FIELDS_VALIDATORS } from 'freshservice/constants/common/validator';
import { TIME_FORMATS } from 'freshservice/constants/clients/contacts'
import populateValidations from 'freshservice/utils/populate-validations';
import { validator } from 'ember-cp-validations';
import { buildValidations } from 'ember-cp-validations';
import { handleFormFailure } from 'freshservice/utils/clients/common';
import { schedule } from '@ember/runloop';
import { VALID_IMAGE_TYPES } from 'freshservice/constants/clients/common';

export default class ContactForm extends Component {
    @service formservFormSchema;
    @service flashMessages;
    @service intl;
    @service freshidUserInfo;

    @tracked schemaLoaded = false;
    @tracked basicInfoSchema = { fields: [] };
    @tracked additionalInfoSchema = { fields: [] };
    @tracked showErrors = false;
    @tracked submitDisabled = true;
    @tracked showEditEmail = false;
    @tracked isNewEmailValid = false;
    @tracked newEmail = '';
    @tracked showEmailTakenError = false;
    additionalInfoContainer;

		validImageTypes=VALID_IMAGE_TYPES;

    get isEditMode () {
        return this.args.mode === 'edit';
    }

		get isModernUI () {
			return window.mode === 'modern-ui';
		}

    constructor() {
        super(...arguments);
        this.generateFormSchema.perform();
    }

    @task(function* () {
        this.schemaLoaded = false;
        const formSchema = yield this.formservFormSchema.generateFormSchema(
            'requesterField',
            {
                onBeforeFieldMap: this.onBeforeFieldMap.bind(this),
                onAfterFieldMap: this.onAfterFieldMap.bind(this),
            }
        );
				const hasCustomField = formSchema.fields.some((field) =>  field.name.includes('customFields.'));
				if(hasCustomField && !this.args.model.customFields) {
					this.args.model.set('customFields', {});
				}
        formSchema.fields.map((item) => {
            item.userFieldsGroupName === 'basic_information' ? this.basicInfoSchema.fields.push(item) : this.additionalInfoSchema.fields.push(item)
        });
        this.basicInfoSchema.formOptions = {
            // pass false via config to get new inline search for single select dropdowns
            // This is required to auto focus on the input element in the autocomplete search field on clicking tab key
            allowRenderLikeSIC: false
        }
        this.additionalInfoSchema.formOptions = {
            // pass false via config to get new inline search for single select dropdowns
            // This is required to auto focus on the input element in the autocomplete search field on clicking tab key
            allowRenderLikeSIC: false
        }
        this.schemaLoaded = true;
        let validationsJSON = populateValidations(formSchema.fields, {
            camelize: true,
            disableCamelizeForCustomFields: true,
            customValidator: COMMON_FIELDS_VALIDATORS,
        }) || {};
        // custom validations
        validationsJSON.primaryEmail = {
            validators: [
                validator('presence', {
                    presence: true,
                    allowBlank: false,
                }),
                validator('length', {
                    max: 255,
                }),
                validator('format', {
                    messageKey: 'fs.validation.invalid_email',
                    allowBlank: true,
                    regex: /^[^\s@]+@[^\s@]+\.[^\s@]+$/g
                })
            ],
	    };
        let nameValidation = [
            validator('presence', {
                presence: true,
                allowBlank: false,
            }),
            validator('length', {
                max: 128, //retaining validation applied in Backend
            })
        ]
        validationsJSON.firstName = { validators: nameValidation };
        validationsJSON.lastName = { validators: nameValidation };
        validationsJSON.phone?.push(
            validator('format', {
                messageKey: 'fs.validation.invalid_phone_number_format',
                allowBlank: true,
                regex: /^[+]*[(]{0,1}[0-9]{1,3}[)]{0,1}[-\s/0-9]*$/g
            })
        );
        validationsJSON.mobile?.push(
            validator('format', {
                messageKey: 'fs.validation.invalid_phone_number_format',
                allowBlank: true,
                regex: /^[+]*[(]{0,1}[0-9]{1,3}[)]{0,1}[-\s/0-9]*$/g
            })
        );
        const fieldValidations = buildValidations(validationsJSON);
        this.args.model.reopen(fieldValidations);
    })
    generateFormSchema;

    onBeforeFieldMap(field, processArgs) {
        // In case of department head and prime user, set fieldType to default_requester, such that the field is rendered as a searchable dropdown
        field.userFieldsGroupName = processArgs._options.userFieldsGroupName;
        switch (field.name) {
            case 'department':
                field.fieldType = 'default_department';
                processArgs._options.link = `/search/autocomplete/departments?workspace_id=${this.args.clientId}`;
                processArgs.fieldType = 'auto-complete';
                field.placeholder = this.intl.t("fs.clients.placeholders.enter_department_name");
                processArgs._options.fieldOptions = {
                    allowClear: true,
                    multiple: false,
                    creatable: false,
                    autofocus: true,
                };
                break;
            case 'department_head':
                // If the department field is selected enable the canSeeAllTicketsFromAssociatedDepartments field else disabling it
                processArgs._options.hasEditPermission = !!this.args.model.departmentId;
                break;
            case 'location_id': {
                field.fieldType = 'default_location';
                const hostURL = ENV.environment === 'development' ? ENV.APP.hostURL : '';
                processArgs.fieldType = 'auto-complete';
                processArgs._options.fieldOptions = {
                    allowClear: true,
                    multiple: false,
                    creatable: false,
                    ignoreSearchUrlPath: true
                };
                processArgs._options.link = `${hostURL}/api/_/locations?location_dropdown=true&workspace_id=${this.args.clientId}`;
                processArgs._options.optionTargetPath = 'locations';
                processArgs._options.optionLabelPath = 'name';
                break;
            }
            case 'reporting_manager':
                field.fieldType = 'default_requester';
                processArgs._options.link = `/search/autocomplete/requesters?belongs_to_workspace_id=${this.args.clientId}`;
                processArgs._options.optionLabelPath = 'details';
                processArgs.fieldType = 'auto-complete';
                field.placeholder = this.intl.t("fs.clients.placeholders.enter_reporting_manager_name");
                processArgs._options.fieldOptions = {
                    allowClear: true,
                    multiple: false,
                    creatable: false,
                };
                break;
            case 'time_format':
                processArgs._options.getChoices = TIME_FORMATS;
                processArgs._options.allowNull = false;
                processArgs._options.fieldOptions = {
                    allowClear: false
                }
                break;
            case 'last_name':
                field.required = true;
                break;
            case 'language':
            case 'time_zone':
                processArgs._options.optionLabelPath = 'name';
                processArgs._options.optionValuePath = 'value';
                processArgs._options.allowNull = false;
                processArgs._options.fieldOptions = {
                    allowClear: false
                }
                break;
            //Todo: Add support for multi-email field
            // case 'email':
            //     field.fieldType = 'multi_email_field';
            //     processArgs.fieldType = 'multi-email-field';
            //     processArgs._options.fieldOptions = {
            //         placeholder: 'Email',
            //         disabled: true,
            //     };
            //     break;
            default:
                break;
        }
				// For contact - dropdown custom fields, BE expects the `value` to be sent in the payload
				if (field.type === 'custom_dropdown' && (field.dom_type === 'dropdown_blank' || field.dom_type === 'dropdown') && field.choices.length) {
					processArgs._options.optionValuePath = 'value';
					processArgs._options.allowNull = false;
					processArgs._options.fieldOptions = {
						allowClear: true
					}
				}
    }

    onAfterFieldMap(field, fieldConfig) {
        //setting this to split form into two sections for basic and additional info
        fieldConfig.userFieldsGroupName = field.user_field_group_api_name;
    }

    @action
    onModelClose() {
        this.showErrors = false;
        this.newEmail = '';
        this.isNewEmailValid = false;
        this.args.model.rollbackAttributes();
        this.args.onModelClose();
    }

    @action
    update(contactModel, fieldName, value) {
        this.submitDisabled = false;
        if (fieldName.startsWith('customFields.') && !contactModel.customFields) {
            contactModel.set('customFields', {});
        }
        contactModel.set(fieldName, value);
        switch (fieldName) {
            case 'email':
                contactModel.set('primaryEmail', value);
                break;
            case 'phone':
                contactModel.set('workPhoneNumber', value);
                break;
            case 'mobile':
                contactModel.set('mobilePhoneNumber', value);
                break;
            case 'reportingManager':
                contactModel.set('reportingManagerId', value?.id);
                break;
            case 'locationId':
                contactModel.set('location', value);
                break;
            case 'departmentHead':
                contactModel.set('canSeeAllTicketsFromAssociatedDepartments', value);
                break;
            case 'changeDepartmentHead':
                contactModel.set('canSeeAllChangesFromAssociatedDepartments', value);
                break;
            case 'ticketWorkspaceHead':
                contactModel.set('canSeeAllTicketsFromAssociatedWorkspaces', value);
                break;
            case 'description':
                contactModel.set('backgroundInformation', value);
                break;
            case 'secondaryEmails':
                contactModel.set('secondaryEmails', value.length ? [...value] : []);
                break;
            case 'departmentId':
                this.updateDepartmentRelatedFields(value);
                break;
        }
        // custom field change is not detected by ember, so we need to manually set the value
        if(fieldName.split('.').length > 1) {
            let [key, subKey] = fieldName.split('.');
            if (key === 'customFields'){
                contactModel.set(key, { ...contactModel.customFields, [subKey]: value });
            }
        }
    }

    @action
    async saveContact() {
        try {
            this.submitDisabled = true;
            this.showErrors = true;
            let { validations } = await this.args.model.validate();
            if (!validations.isValid) {
                schedule('afterRender', () => {
                    const errorFieldInput = document.querySelector(".form-field.form-field--has-errors > input");
                    errorFieldInput?.scrollIntoView({ block: "start" });
                    errorFieldInput?.focus();
                });
                return;
            }
            await this.args.model.save({
                adapterOptions: {
                    clientId: this.args.clientId,
                },
            });
            !this.isEditMode && this.args.saveSuccessCallback(this.args.model);
            this.flashMessages.success(
                this.intl.t(`fs.clients.flash_message.${ this.isEditMode ? 'updation_success' : 'creation_success'}`, {
                    module: this.intl.t("fs.modules.contact"),
										moduleName: 'contact'
                })
            );
            this.onModelClose();
        } catch (err) {
            this.submitDisabled = false;
            if (err?.errors.length) {
                this.showEmailTakenError = false;
                err.errors.forEach((error) => {
                    if (error.code === 'duplicate_value' && error.field === 'primary_email') {
                        this.showEmailTakenError = true;
                        return;
                    }
                });
            }
            !this.showEmailTakenError && handleFormFailure(this.flashMessages, this.intl, err);
        }
    }

    @task(function* () {
        try {
            this.isNewEmailValid = false;
            let res = yield this.freshidUserInfo.getUserInfo.perform(this.newEmail, this.args.model.primaryEmail);
            if (res.existing_user) {
                this.showEmailTakenError = true;
            } else {
                this.isNewEmailValid = true;
                this.showEmailTakenError = false;
            }
        } catch (err) {
            handleFormFailure(this.flashMessages, this.intl, err);
        }
    }) validateNewEmail;

    @action
    confirmNewEmail() {
        if (this.isNewEmailValid && this.newEmail) {
            this.args.model.set('primaryEmail', this.newEmail);
        }
        this.showEditEmail = false;
    }

    @action
    updateEmail() {
        this.showEditEmail = true;
        this.newEmail = '';
        this.isNewEmailValid = false;
        this.showEmailTakenError = false;
    }

    @action
    updateDepartmentRelatedFields(selectedDepartment) {
        // If the selected department is removed/cleared, we set the canSeeAllTicketsFromAssociatedDepartments to false.
        // canSeeAllTicketsFromAssociatedDepartments should be enable only when a department is selected.
        if(!selectedDepartment) {
            this.args.model.set('canSeeAllTicketsFromAssociatedDepartments', false);
        }
        let canSeeAllTicketsField = this.additionalInfoContainer.querySelector('[formserv-field-name="departmentHead"] input');
        canSeeAllTicketsField && (canSeeAllTicketsField.disabled = !selectedDepartment);
    }

    @action
    onModalBodyInsert(element) {
        // Caching the additional info container element
        // This is used to enable/disable the canSeeAllTicketsFromAssociatedDepartments field based on the selected department.
        this.additionalInfoContainer = element;
    }

    willDestroy() {
        super.willDestroy(...arguments);
        this.additionalInfoContainer = null;
    }
}
