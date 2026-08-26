import { action, set, get } from '@ember/object';
import { task } from 'ember-concurrency';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import translatePaths from 'freshservice/utils/translate-path-value';
import NewAnnouncementChannelComponent from 'freshservice/components/module-dashboard/announcement-widget/form/channel/component';
import { CHANNEL_STATE_MAP } from 'freshservice/constants/dashboard/announcement-widget';
import { MSP_CHANNEL_FORM_SCHEMA } from 'freshservice/msp/constants/dashboard/announcement-widget';

export default class MSPAnnouncementChannelComponent extends NewAnnouncementChannelComponent {

	fieldNameToHintComponentMap = {};
	// In ITSM component alone, we are using loadFormDependencies task and we have a check for 'lastPerformed.isFinished' in the common template.hbs,
	// so we are setting the 'isFinished' to true in MSP component to override the check used in template.hbs.
	loadFormDependencies = {lastPerformed: {
		isFinished: true
	}}

	setFormFieldsAndModel() {
		this.setFormSchema();
		this.setDefaultValues();
		this.disableChildFields();
	}

	setFormSchema() {
		this.formSchema = deepCloneNestedObject(MSP_CHANNEL_FORM_SCHEMA);
		translatePaths(this.formSchema, this.intl);
		this.updateAdditionalEmailFieldLabel();
	}

	updateAdditionalEmailFieldLabel() {
		const isEmailAudienceSelected = this.model.get('additionalConfig.email_all_audience');
		const labelKey = isEmailAudienceSelected ?
			'fs.dashboard.announcements.multi_step_form.channel.add_additional_email'
				: 'fs.dashboard.announcements.multi_step_form.channel.add_email_recipient';

		let emailField = this.formSchema.fields.find(field => field.name === 'email');
		// update the label of the additional emails field based on the selection of the email audience checkbox field
		let additionalEmailsField = emailField.fields.find(field => field.name === 'additional-emails');
		additionalEmailsField.label = `${this.intl.t(labelKey)}`;
		emailField = {
			...emailField,
			fields: emailField.fields.map(subField => {
				return (subField.name === 'additional-emails') ? additionalEmailsField : subField
			})
		};
		this.formSchema = {
			...this.formSchema,
			fields: this.formSchema.fields.map(field => {
				return (field.name === 'email') ? emailField : field
			})
		};
	}

	setDefaultValues(){
		if (!this.model.additionalConfig) {
			/**
			 **	New fragments are created through the 'store.createFragment' and assigned directly.
			 **	Setting default values for 'additionalConfig' in model without using 'store.createFragment' will not work. If we do so it will not throw any errors but the 'additionalConfig' attribute will be sent as empty Object({}) in request payload.
			 */

			set(this.model, 'additionalConfig', this.store.createFragment('fragments/announcement/additional-config'));
		}
	}

	@action
	onFormUpdate(model, property, value) {
		if(model.get(property) === value) return;

		set(model, property, value);
		if(property === 'additionalConfig.email_all_audience') {
			this.updateAdditionalEmailFieldLabel();
		}
	}

	@action
	onFieldChange(propertyName, field, value){
		if(field === 'toggle'){

			if(get(this.model, CHANNEL_STATE_MAP[propertyName])===value) return;

			set(this.model, CHANNEL_STATE_MAP[propertyName], value);
			set(this.model, 'additionalConfig', this.model.additionalConfig.toJSON());

			let channelType = this.formSchema.fields.find(field=>field.name===propertyName);
			channelType?.fields?.forEach(field=> {
				set(field, 'editable', value);
			});

			if(propertyName === 'email') {
				this.updateAdditionalEmailFieldLabel();
			}
		}
	}

	@(task(function*(){

		let isFieldValidationsValid = yield this.fieldValidations.perform();

		if(!isFieldValidationsValid) return;

		if(this.model.hasDirtyAttributes){
			yield this.saveModel.perform();
		}

	})).drop() onPublish;
}
