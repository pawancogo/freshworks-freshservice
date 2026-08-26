import window from 'ember-window-mock';
import Component from '@glimmer/component';
import classic from 'ember-classic-decorator';
import ENV from 'freshservice/config/environment';

import { run } from '@ember/runloop';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { pluralize } from 'ember-inflector';
import { tracked } from '@glimmer/tracking';
import { getOwner } from '@ember/application';
import { validator } from 'ember-cp-validations';
import { inject as service } from '@ember/service';

import POJOModel from 'freshservice/utils/pojo-model';
import { FROALA_TOOLBAR_OPTIONS_DEFAULT } from 'freshservice/constants/froala-editor/default';
import { getShowPageRoute } from 'freshservice/utils/common';

const MEETING_VALIDATORS = { subject: validator('presence', { presence: true }) };
const COMMENT_VALIDATORS = { comments: validator('length', { min: 1, max: 1000 }) };

@classic class CommentModel extends POJOModel(['comments'], COMMENT_VALIDATORS) {}
@classic class MeetingSummaryModel extends POJOModel(['subject', 'description'], MEETING_VALIDATORS) {}

export default class UiComponentsCabMeetingComponent extends Component {
	moduleName = this.args.moduleName;
	popperOptions = {
		modifiers: {
			computeStyle: {
				enabled: false
			},
			applyStyle: {
				enabled: true,
				fn: (data) => {
					this.setTooltipPosition(data);
				}
			}
		}
	};

	@service intl;
	@service fetch;
	@service router;
	@service flashMessages;

	// banner
	@tracked next;
	@tracked previous;
	@tracked entities;
	@tracked showBanner = false;

	// models
	@tracked meetingSummaryModel = MeetingSummaryModel.create(getOwner(this).ownerInjection());
	@tracked commentModel = CommentModel.create(getOwner(this).ownerInjection());

	// modals
	@tracked commentModal = false;
	@tracked endMeetingConfirmModal = false;
	@tracked meetingSummaryModal = false;

	constructor() {
		super(...arguments);
		this.getAssociatedEntities.perform();
	}

	get meetingId() {
		return this.router?.currentRoute?.queryParams?.meeting_id;
	}

	get entityRoute() {
		return getShowPageRoute(pluralize(this.moduleName));
	}

	get meetingSchema() {
		return {
			fields: [
				{
					name: 'subject',
					label: this.intl.t('fs.common.subject'),
					inputType: 'text-field',
					placeholder: this.intl.t('fs.common.subject'),
					editable: true,
					required: true
				},
				{
					name: 'description',
					label: this.intl.t('fs.common.summary.title'),
					inputType: 'textarea-field',
					required: false,
					editable: true,
					fieldOptions: {
						...FROALA_TOOLBAR_OPTIONS_DEFAULT.fieldOptions,
						richText: true,
						useDivOnEnter: true,
						skipEmptyBR: true,
						hasCustomEvents: true,
						customEventsArray: [{ event: 'wrapFont', callback: null }],
						placeholderText: this.intl.t('fs.common.modules.cab_meeting.meeting_summary'),
						imageUploadURL: ENV.environment === 'development' ? `${ENV.APP.hostURL}/api/_/inline_images` : '/api/_/inline_images',
					}
				}
			]
		}
	}

	get commentSchema() {
		return {
			fields: [
				{
					name: 'comments',
					label: this.intl.t('fs.common.comment'),
					inputType: 'textarea-field',
					placeholder: this.intl.t('fs.common.modules.cab_meeting.add_comment'),
					required: false,
					editable: true
				}
			]
		}
	}

	get queryParams() {
		return { current_tab: 'details', meeting_id: this.meetingId };
	}

	get parentModel() {
		return this.args.parentModel;
	}

	get currentActive() {
		return this.activeEntity();
	}

	get prevLink() {
		let index = this.activeEntity();
		return index === 0 ? false : this.entities[index - 1]?.id;
	}

	get nextLink() {
		let index = this.activeEntity();
		return index === (this.entities.length - 1) ? false : this.entities[index + 1]?.id;
	}

	@action
	goToCABShowPage() {
		window.location = `/itil/cab_meetings/${this.meetingId}`;
	}

	@action
	activeEntity() {
		return this.entities.findIndex(x => x.id === +this.parentModel.id) || 0;	
	}

	@action
	closeAction(type, el) {
		if(type === 'end-meeting') {
			this.endMeetingConfirmModal = !this.endMeetingConfirmModal;
			this.focusTo(el);
		} else if(type === 'summary') {
			this.meetingSummaryModal = !this.meetingSummaryModal;
		} else if(type === 'meeting') {
			this.goToCABShowPage();
		} else if(type === 'focus') {
			this.focusTo(el);
		}
	}

	@action
	focusTo(el) {
		run.later(() => document.querySelector(el)?.focus(), 200);
	}

	@action
	openSummartModal() {
		this.endMeetingConfirmModal = true;
		this.getSummary.perform();
	}

  @action
	setTooltipPosition(tooltipAttr) {
		let trigger = tooltipAttr.instance.reference;
		let content = tooltipAttr.instance.popper;

		let { top, left } = trigger.getBoundingClientRect();

		content.style.left = `${left}px`;
		content.style.top = `${top + 20}px`;
	}

	@action
	handleError() {
		this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
	}

	@(task(function* () {
		yield this.fetch
			.request(`cab_meetings/${this.meetingId}/associated_${pluralize(this.moduleName)}`, {
				method: 'GET'
			})
			.then((res) => {
				this.entities = res[`itil_${pluralize(this.moduleName)}`];
				this.showBanner = true;
				run.later(() => {
					let sidebar = document.querySelector('#widgets-sidebar');
					sidebar?.style?.setProperty('height', `calc(100% - 118px`);
				});
			})
			.catch(this.handleError);
	}).drop())
	getAssociatedEntities;

	@(task(function* () {
		yield this.fetch
			.request(`cab_meetings/${this.meetingId}/meeting_summary`, {
				method: 'GET'
			})
			.then((res) => {
				this.meetingSummaryModel.set(res);
				this.meetingSummaryModal = true;
			})
			.catch(this.handleError);
	}).drop())
	getSummary;

	@(task(function* () {
		let { validations } = yield this.commentModel.validate();

		if(validations.isValid) {
			const body = { comments: this.commentModel.comments || '' };
			yield this.fetch
				.request(`cab_meetings/${this.meetingId}/save_agenda_comment?${this.moduleName}_id=${this.parentModel.id}&ember=true`, {
					method: 'PUT',
					body
				})
				.then(() => {
					this.commentModal = false;
					this.closeAction('focus', '#add-comment');
				})
				.catch(this.handleError);
		}
	}).drop())
	saveComment;

	@(task(function* () {
		yield this.fetch
			.request(`cab_meetings/${this.meetingId}/get_agenda_comment?${this.moduleName}_id=${this.parentModel.id}&ember=true`, {
				method: 'GET'
			})
			.then((res) => {
				this.commentModel.set({ comments: res?.cab_agenda?.comments });
				this.commentModal = true;
			})
			.catch(this.handleError);
	}).drop())
	getComment;

	@(task(function* () {
		let { validations } = yield this.meetingSummaryModel.validate();

		if(validations.isValid) {
			yield this.fetch
				.request(`cab_meetings/${this.meetingId}/send_cab_summary?${this.moduleName}_id=${this.parentModel.id}`, {
					method: 'POST',
					body: this.meetingSummaryModel.toJSON()
				})
				.then(() => {
					this.meetingSummaryModal = false;
					this.endMeetingConfirmModal = false;
					this.goToCABShowPage();
				})
				.catch(this.handleError);
		}
	}).drop())
	sendSummary;
}
