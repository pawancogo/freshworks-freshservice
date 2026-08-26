import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action, set, get } from '@ember/object';
import { task, all } from 'ember-concurrency';
import { run } from '@ember/runloop';
import { tracked } from '@glimmer/tracking';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import translatePaths from 'freshservice/utils/translate-path-value';
import { camelize } from '@ember/string';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { CHANNEL_FORM_SCHEMA, SLACK_PUBLISH_OPTIONS_HINT,
	AUDIENCE_STRINGS,CHANNEL_STATE_MAP, SERVICEBOT_USER_ENDPOINT,
	MODEL_ATTR_TAB_NAME, API_MODEL_ATTR_MAPPINGS, ATTR_LABEL_MAP, ATTR_CUSTOM_ERROR_MSG,
	SLACK_PUBLISH_OPTIONS, ERROR_TABS_INIT, TAB_INDEX_MAP } from 'freshservice/constants/dashboard/announcement-widget';
import MultiSlackWorkspace from 'freshservice/Class/announcement-widget/multi-slack-workspace';
import FormSchemaHelper from 'freshservice/Class/form-fields/form-schema-helper';

export default class NewAnnouncementChannelComponent extends Component {
	@service intl;
	@service currentAccount;
	@service currentUser;
	@service fetch;
	@service store;
	@service flashMessages;

	isSlackAuthorized = false;
	showSlackAuthorizeAlert = false;
	attrLabelMap = ATTR_LABEL_MAP(this.intl);
	attrCustomErrorMsg = ATTR_CUSTOM_ERROR_MSG(this.intl);
	isEditingAnnouncement = !this.model.isNew;
	@tracked blinkAlertMessage = false;
	@tracked slackOAuthUrl='';
	@tracked formSchema;

	formSchemaHelper;

	fieldNameToHintComponentMap = {
		"additionalConfig.slack.publish_type": SLACK_PUBLISH_OPTIONS_HINT
	};

	formUpdateHandler = {
		'additionalConfig.slack.channel_ids': this.handleSlackChannelIdsChange,
		'additionalConfig.slack.workspace_id': this.handleSlackWorkspaceChange,
		'additionalConfig.slack.publish_type': this.handleSlackPublishTypeChange
	}

	validationsJSON = {};

	get model(){
		return this.args.model
	}

	get slackAppInstalled(){
		return !!this.currentAccount.installedApps.service_bot_slack;
	}

	get showPublishHint() {
		return this.slackAppInstalled && this.model.additionalConfig?.slack?.enabled;
	}

	get isVisibilityNone(){
		return this.model?.visibility === AUDIENCE_STRINGS.NONE;
	}
	get atleastOneChannelEnabled(){
		// eslint-disable-next-line no-unused-vars
		for(let channel in CHANNEL_STATE_MAP){
			if(get(this.model, CHANNEL_STATE_MAP[channel])) return true;
		}
		return false;
	}
	get blinkClass(){
		return this.blinkAlertMessage && "blink-alert" || "";
	}

	get canPublishOptionsEnabled(){
		let channelIds = get(this.model, 'additionalConfig.slack.channel_ids');
		return !this.isDifferentUser && !!channelIds.length;
	}

	get shouldShowResendAlert() {
		const announcementState = this.model.state;
		return announcementState === 'active' || announcementState === 'archived';
	}

	get isPublishOptionsVisible(){
		return !this.formSchemaHelper.getFieldProperty('additionalConfig.slack.publish_type', 'hidden');
	}
	get canCheckSlackAuthorization(){
		return this.isPublishOptionsVisible && this.model.additionalConfig.slack.enabled && this.model.additionalConfig.slack.publish_type === SLACK_PUBLISH_OPTIONS.USER && !this.isSlackAuthorized;
	}

	get isDifferentUser(){
		return !this.model.isNew && this.currentUser.userId !== this.model.createdById;
	}

	get publishOptionsHint(){
		return this.isDifferentUser ? "slack_publish_options_not_available" :"slack_publish_options_hint"
	}

	constructor(){
		super(...arguments);
		this.setFormFieldsAndModel();
	}

	setFormFieldsAndModel() {
		this.setFormSchema();
		this.initMultiSlackWorkspace();
		this.setDefaultValues();
		this.loadFormDependencies.perform();
		this.normalizePublishType();
		this.normalizeSendAs();
		this.disableChildFields();
	}

	setFormSchema() {
		this.formSchema = deepCloneNestedObject(CHANNEL_FORM_SCHEMA(this.currentAccount));
		this.formSchemaHelper = new FormSchemaHelper(this.formSchema);
		translatePaths(this.formSchema, this.intl);
	}

	initMultiSlackWorkspace(){
		this.multiSlackWS = new MultiSlackWorkspace(this, {
			model: this.model,
			updateSlackWorkspacesSchema: this.updateSlackWorkspacesSchema,
			updateSlackGroupsSchema: this.updateSlackGroupsSchema,
			updateModelSlackChannelIds: this.updateModelSlackChannelIds
		});
	}

	normalizePublishType() {
		let publishType;

		//* If its different user editing the announcement, it should always be bot
		if(this.isDifferentUser){
			publishType = SLACK_PUBLISH_OPTIONS.BOT;
		}
		else{
			publishType = this.model.additionalConfig.slack.send_as ? SLACK_PUBLISH_OPTIONS.USER : SLACK_PUBLISH_OPTIONS.BOT;
		}

		set(this.model, 'additionalConfig.slack.publish_type', publishType);
	}

	normalizeSendAs(){
		//* If its different user editing the announcement, it should always be bot i.e null
		if(this.isDifferentUser){
			set(this.model, 'additionalConfig.slack.send_as', null);
			this.setAdditionalConfigFragment();
		}
	}

	disableChildFields() {
		this.formSchema.fields.forEach(card => {
			const isEnabled = get(this.model, CHANNEL_STATE_MAP[card.name]);
			if (!isEnabled) {
				card.fields?.forEach(field => {
					set(field, 'editable', false);
				})
			}
		});
	}

	setDefaultValues(){
		if (!this.model.additionalConfig) {
			/**
			 **	New fragments are created through the 'store.createFragment' and assigned directly.
			 **	Setting default values for 'additionalConfig' in model without using 'store.createFragment' will not work. If we do so it will not throw any errors but the 'additionalConfig' attribute will be sent as empty Object({}) in request payload.
			 */

			set(this.model, 'additionalConfig', this.store.createFragment('fragments/announcement/additional-config'));
		}

		if(!this.model.isNew){
			const isPublishOptionsEditable = !this.isDifferentUser && this.model.additionalConfig.slack.channel_ids?.length;
			this.updatePublishOptions('editable', isPublishOptionsEditable);
		}
	}

	canShowSlackAuthorizeAlert(){
		let showAlert = this.canCheckSlackAuthorization;

		if(showAlert){
			set(this, 'showSlackAuthorizeAlert', true);
		}
		else{
			set(this, 'showSlackAuthorizeAlert', false);
		}
	}

	displayErrors(errorAttributes, isBackendError){
		let minIndex = 3;
		let errorTabs = deepCloneNestedObject(ERROR_TABS_INIT);
		let showGenericError = false;

		//*Finding tabs that has errors and min tab index that has errors
		errorAttributes.forEach(attr=>{
			let modelAttr = isBackendError ? this.getModelAttrName(attr) : attr;
			let errorTabName = MODEL_ATTR_TAB_NAME[modelAttr];
			if(errorTabName){
				if(!errorTabs[errorTabName]) errorTabs[errorTabName] = true;
				if(minIndex > TAB_INDEX_MAP[errorTabName]) minIndex = TAB_INDEX_MAP[errorTabName];
			}
			else{
				showGenericError = true;
			}
		})

		this.args.updateErrorTabs(errorTabs);

		if(minIndex!==3) this.args.updateActiveTab(minIndex);

		if(isBackendError){
			this.flashMessages.clearMessages();
			errorAttributes.forEach(attr=>{
				let modelAttr = this.getModelAttrName(attr);
				let errorMessage = this.getErrorMessage(modelAttr);

				if(errorMessage){
					this.flashMessages.danger(errorMessage, { timeout: 5 * 1000 });
				}
				else{
					showGenericError = true;
				}
			})
		}

		//*Showing generic error message as a fallback if any attribute mapping was missed in constants or any new attribute error was thrown from backend that is not present in the constant mappings
		if(showGenericError){
			this.flashMessages.danger(this.intl.t('fs.dashboard.announcements.multi_step_form.error_messages.some_fields_invalid'));
		}
	}

	getErrorMessage(attr){
		if(this.attrCustomErrorMsg[attr]) return this.attrCustomErrorMsg[attr];
		let attrLabel = this.attrLabelMap[attr] || '';

		if(attrLabel) return this.intl.t('fs.validation.invalid_value', { property: attrLabel });

		return '';
	}

	getModelAttrName(attr){
		return API_MODEL_ATTR_MAPPINGS[attr] || camelize(attr)
	}

	updatePublishOptions(property, value){
		this.formSchemaHelper.updateField('additionalConfig.slack.publish_type', {[property]: Boolean(value)});

		if(!value && this.model.additionalConfig.slack.publish_type=== SLACK_PUBLISH_OPTIONS.USER){
			set(this.model, 'additionalConfig.slack.publish_type', SLACK_PUBLISH_OPTIONS.BOT);
			set(this, 'showSlackAuthorizeAlert', false); //*Hiding authorize alert as we are setting publish type to bot
		}
	}

	setAdditionalConfigFragment(){
		// PUT requests are sent with empty payload for changes in deeply nested model fragment
		// setting the model fragment fixes that (temporary fix)
		set(this.model, 'additionalConfig', this.model.additionalConfig.toJSON());
	}

	@action
	handleError(error){
		console.error(error); // eslint-disable-line no-console
		this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
	}

	@action
	handleBackendErrors(errorResponse){
		let response = errorResponse.errors[0];
		if(response?.status === HTTP_STATUS_CODES.BadRequest){
			console.error(errorResponse); // eslint-disable-line no-console
			let errorAttributes = response.errors?.map(error=>error.field) || [];
			this.displayErrors(errorAttributes, true)
		}
		else{
			this.handleError(errorResponse);
		}
	}

	@action
	updatePortalVisibility(){
		set(this.model, 'visibleInPortal', !this.isVisibilityNone);
	}

	@action
	onFieldChange(propertyName, field, value){
		if(field==='toggle'){
			//TODO: Move all toggle buttons inside the form-schema as a form-field and pass required props to it. By doing this we can avoid the iteration and also we can avoid using this onFieldChange method & use the onFormUpdate as a common method.

			if(get(this.model, CHANNEL_STATE_MAP[propertyName])===value) return;

			set(this.model, CHANNEL_STATE_MAP[propertyName], value);
			set(this.model, 'additionalConfig', this.model.additionalConfig.toJSON());

			let channelType = this.formSchema.fields.find(field=>field.name===propertyName);


			/**
			 * Publish type options shouldn't be enabled if no channel is selected
			 * So making an additional check for publish type if toggle is turned on
			 */
			channelType?.fields?.forEach(field=>{

				let isEditable = (field.name==='additionalConfig.slack.publish_type' && value) ? this.canPublishOptionsEnabled : value;

				set(field, 'editable', isEditable);
			})

			//*re-checking if we can show alert message or not, on slack enabled / disabled
			if(propertyName==='slack'){
				this.canShowSlackAuthorizeAlert();
			}

		}
	}

	@action
	handleSlackChannelIdsChange(value){
		if (!this.isDifferentUser) {
			this.updatePublishOptions('editable', value.length);
		}
	}

	@action
	handleSlackWorkspaceChange(value){
		this.multiSlackWS.onSlackWSChange(value);
	}

	@action
	handleSlackPublishTypeChange(value){
		this.canShowSlackAuthorizeAlert(); //* this should be called after setting model

		let sendAs = value === SLACK_PUBLISH_OPTIONS.USER ? this.currentUser.userEmail : null;
		set(this.model, 'additionalConfig.slack.send_as', sendAs);
	}

	@action
	onFormUpdate(model, property, value) {
		if(model.get(property) === value) return;
		set(model, property, value);

		this.formUpdateHandler[property]?.(value);

		if (property.startsWith('additionalConfig.slack')) {
			this.setAdditionalConfigFragment();
		}
	}

	@action
	updateSlackWorkspacesSchema(slackWorkspaces){
		this.formSchemaHelper.updateField('additionalConfig.slack.workspace_id', { getChoices: slackWorkspaces });
	}

	@action
	updateSlackGroupsSchema(slackGroups){
		this.formSchemaHelper.updateField('additionalConfig.slack.channel_ids', { getChoices: slackGroups });
	}

	@action
	updateModelSlackChannelIds(value){
		set(this.model, 'additionalConfig.slack.channel_ids', value);
		this.updatePublishOptions('editable', Boolean(value.length));
	}

	@(task(function*(){

		let isSlackAuthValid = yield this.validateSlackAuthorization.perform();

		let isFieldValidationsValid = yield this.fieldValidations.perform();

		if(!isSlackAuthValid || !isFieldValidationsValid) return;

		if(this.model.hasDirtyAttributes){
			yield this.saveModel.perform();
		}

	})).drop() onPublish;

	@(task(function*(){
		const isNewAnnouncement = this.model.isNew;
		const message = isNewAnnouncement ? 'created_message' : 'updated_message';
		let response = yield this.model.save().catch(this.handleBackendErrors);
		if(response){
			this.flashMessages.success(this.intl.t(`fs.dashboard.announcements.${message}`));

			/**
			**Using the same formSuccessCallback method which is used in the existing announcement form as well.
			**Any changes in announcement view or update that is specific to new announcement form can be handled by passing a flag to this method.
			*/
			this.args.formSuccessCallback(response, isNewAnnouncement);
		}

	})).drop() saveModel;

	@(task(function*(){
		let isSlackAuthValid = true;
		//By default slack.publish_type will be 'bot'
		let reCheckAuthStatus = this.canCheckSlackAuthorization;

		if(reCheckAuthStatus){
			yield this.fetchSlackUserData.perform();
			this.canShowSlackAuthorizeAlert();
			isSlackAuthValid = this.isSlackAuthorized;
		}

		if(!isSlackAuthValid){
			set(this, 'blinkAlertMessage', true);
			//* Using run.later to remove the animate class. If we didn't remove, next time it won't blink.
			run.later(()=>set(this, 'blinkAlertMessage', false), 2000);
			return;
		}

		return true;

	})).drop() validateSlackAuthorization;

	@(task(function*(){
		this.args.updateCurrentDateTime(); //*Updating currentDateTime to re-compute schedule page validations

		let { validations } = yield this.model.validate();

		if(validations.isInvalid){
			let errorAttributes = validations.errors.map(error=>error.attribute);
			this.displayErrors(errorAttributes);
			return;
		}

		return true;
	})).drop() fieldValidations;

	@(task(function *(){
		let userData = yield this.fetch.request(SERVICEBOT_USER_ENDPOINT).catch(error=>console.error(error)) // eslint-disable-line no-console

		if(userData?.slack){
			if(userData.slack.oauth_done) this.isSlackAuthorized = true;
			if(userData.slack.oauth_url) this.slackOAuthUrl = userData.slack.oauth_url;
		}
		else{
			//Hiding publish options for users doesn't have access to slack.
			this.updatePublishOptions('hidden', true);
		}

	})).drop() fetchSlackUserData;

	@task(function*(){

		if(this.slackAppInstalled){
			let dependencyArr = [this.fetchSlackUserData.perform()];

			let onLoadDependencies = this.multiSlackWS.getOnLoadDependencies(dependencyArr)

			yield all(onLoadDependencies);

			//Authorize alert is shown below the radio field using EmberWormHole. So used run.next to execute after the fields are rendered.
			run.next(() => this.canShowSlackAuthorizeAlert());
		}

	}).drop() loadFormDependencies;

}
