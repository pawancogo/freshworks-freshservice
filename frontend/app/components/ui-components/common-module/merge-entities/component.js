import Component from '@glimmer/component';

import { A } from '@ember/array';
import { run } from '@ember/runloop';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { loc, htmlSafe } from '@ember/string';
import { isEmpty, isPresent } from '@ember/utils';
import { inject as service } from '@ember/service';

import TimeUtil from 'freshservice/utils/time-util';
import AllyUtils from 'freshservice/utils/ally-utils';
import translatePaths from 'freshservice/utils/translate-path-value';
import { appendAddnKeyBasedOnFlag } from 'freshservice/utils/common';

import { FROALA_TOOLBAR_OPTIONS_DEFAULT } from 'freshservice/constants/froala-editor/default';
import { MERGE_SUBJECT_LENGTH } from 'freshservice/constants/modules';

const toolbarButtons = [
	'bold', 'italic', 'underline', 'textColor',
	'formatOL', 'formatUL',
	'outdent', 'indent',
	'insertLink', 'insertImage', 'insertTable',
	'clearFormatting', 'codeInsert'
];

export default class UiComponentsCommonModuleMergeEntitiesComponent extends Component {
	froalaOptions = translatePaths(FROALA_TOOLBAR_OPTIONS_DEFAULT, this.intl);
	fieldOptions = {
		...this.froalaOptions.fieldOptions,
		richText: true,
		autofocus: true,
		toolbarSticky: false,
		placeholderText: this.intl.t('fs.common.merge_entities.enter_note'),
		replaceWithSpanForPaste: this.args.editorReplacePasteWithSpan ? true : false,
		toolbarButtons,
		tabSpaces: 0,
		tabindex: 0,
		events: {
			blur : () => {
				if(this.showPrimaryNote) {
					document.querySelector('.entity-primary-row').classList.remove('focus-class');
				} else {
					document.querySelector('.entity-secondary-note-form').classList.remove('focus-class');
				}
			},
			focus: () => {
				if(this.showPrimaryNote) {
					document.querySelector('.entity-primary-row').classList.add('focus-class');
				} else {
					document.querySelector('.entity-secondary-note-form').classList.add('focus-class');
				}
			}
		}
	}

	config = this.args.config;
	entities = translatePaths(this.args.searchEntities, this.intl);
	subjectMaxLength = MERGE_SUBJECT_LENGTH;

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
	@service moment;
	@service store;
	@service currentAccount;
	@service flashMessages;

	@tracked disableMerge = false;
	@tracked showMergeView = false;
	@tracked showPrimaryNote = false;
	@tracked showSecondaryNote = false;
	@tracked manualChangedPrimary = false;

	@tracked entity = this.entities[0];
	@tracked selectedEntities = this.args.disableSort ? A([...this.args.selectedEntities]) : A([...this.args.selectedEntities.sortBy('createdAt')]);
	@tracked primaryEntity = this.args.findPrimaryEntity
		? this.args.findPrimaryEntity(this.selectedEntities)?.displayId
		: this.selectedEntities?.firstObject?.displayId;

	@tracked primaryNote = {
		note: null,
		prevNote: null,
		is_private: true,
		custom: false
	};
	@tracked secondaryNote = {
		note: null,
		prevNote: null,
		is_private: true,
		custom: false
	};

	get workspaceId() {
		return null;
	}

	// check if the entities are from different workspaces and return true in MSP mode
	// In ITSM we will return always true
	get workspaceEntitiesValidationFailed() {
		return false;
	}

	get crossWorkspaceErrorMessage() {
		return this.intl.t(`fs.${this.config.modulePlural}.errors.invalid_clients_merge`);
	}

	get totalEntitiesCount() {
		return this.selectedEntities.length >= 30;
	}

	get secondaryEntitiesCount() {
		return this.selectedEntities.length - 1;
	}

	get entityConfig() {
		return this.entities.find(entity => entity.id === this.entity.id);
	}

	get sourceIds() {
		return this.selectedEntities
			.filter((entity) => entity.displayId !== this.primaryEntity)
			.map((entity) => entity.displayId)
	}

	get sourceLinks() {
		let href;
		return this.selectedEntities.filter((entity) => entity.displayId !== this.primaryEntity).map((entity) => {
			href = window.location.origin + loc(this.config.showPageUrl, [entity.displayId]);
			return loc(`<a href='%@' target='_blank' rel='noreferrer noreferrer'>%@</a>`, [href, entity.displayId]);
		});
	}

	get targetLink() {
		let href = window.location.origin + loc(this.config.showPageUrl, [this.primaryEntity]);
		return loc(`<a href='%@' target='_blank' rel='noreferrer noreferrer'>%@</a>`, [href, this.primaryEntity]);
	}

	get preventMerge() {
		let isCanMergeRunning = this.canMergeEntities.isRunning;
		let isMinMaxEntitiesSelected = this.selectedEntities.length < 2 || this.selectedEntities.length > 30;

		return isMinMaxEntitiesSelected || this.disableMerge || isCanMergeRunning || this.workspaceEntitiesValidationFailed;
	}

	getNote(type) {
		let links = this.sourceLinks;

		if(type === 'primary') {

			if(links.length === 1) {
				return this.intl.t('fs.common.merge_entities.primary_note_single', {
					module_first: this.intl.moduleName(this.config.module, { capital: true }),
					module_second: this.intl.moduleName(this.config.module),
					link: links[0].toString()
				});
			} else {
				return this.intl.t('fs.common.merge_entities.primary_note_multiple', {
					modules: this.intl.moduleName(this.config.module, { capital: true }),
					module: this.intl.moduleName(this.config.module),
					links: links.slice(0, links.length - 1).toString(),
					link: links.slice(links.length - 1).toString()
				});
			}

		} else {
			return this.intl.t('fs.common.merge_entities.secondary_note', {
				module: this.intl.moduleName(this.config.module),
				link: this.targetLink
			});
		}
	}

	@action
	entityState(currentState, entity) {
		let derivedDateTime = entity.stats[currentState.state];
		let timeAgo = TimeUtil.getRelativeDateFromNow(derivedDateTime || entity.createdAt, this.moment);

		if(currentState?.agent) {
			return this.intl.t(`fs.common.${currentState.state}`, {
				agent: this.intl.moduleName('agent', { capital: true }),
				time_ago: timeAgo
			});
		} else if(currentState?.requester) {
			return this.intl.t(`fs.common.${currentState.state}`, {
				requester: this.intl.moduleName('requester', { capital: true }),
				time_ago: timeAgo
			});
		} else {
			return this.intl.t(`fs.common.${currentState.state}`, {
				time_ago: timeAgo
			});
		}
	}

	@action
	closeDropdown(e, reset, isOpen) {
		// the moment the add/remove button is clicked, the opposite of add/remove is rendered
		// so checking for it explicitly
		let isAddEntity = e.target.classList.contains('add-entity');
		let isRemoveEntity = e.target.classList.contains('remove-entity');
		let dropdown = document.querySelector('#entity-search-input-wrapper .ember-basic-dropdown-content');

		if((!(dropdown && dropdown.contains(e.target)) && !(isAddEntity || isRemoveEntity)) && isOpen) reset();
	}

	@action
	entitySelectionView() {
		this.showMergeView = false;
		this.showPrimaryNote = false;
		this.showSecondaryNote = false;
		run.next(() => AllyUtils.focusToElement('#go-to-final-merge'));
	}

	@action
	getEntityUrl(displayId) {
		return loc(this.config.showPageUrl, [displayId]);
	}

	@action
	onEntityChange(entity) {
		this.entity = entity;
	}

	@action
	removeEntity(entity) {
		entity = this.selectedEntities.findBy('displayId', entity.displayId || entity.display_id);
		this.selectedEntities.removeObject(entity);
		!this.manualChangedPrimary && this.findAndUpdatePrimaryEntity();
		let content = this.intl.t('fs.common.merge_entities.ally_labels.removed_entity', {
			entity: this.intl.moduleName(this.config.module),
			display_id: entity.displayId || entity.display_id,
			subject: entity.subject,
			requester_name: entity.requester?.name,
			created_at: TimeUtil.getRelativeDateFromNow(entity.createdAt || entity.created_at, this.moment)
		});
		AllyUtils.announceInLiveRegion('#live-region-table-content', content);
	}

	@action
	isEntityAlreadySelected(entity) {
		return isPresent(this.selectedEntities.findBy('displayId', entity.display_id));
	}

	@action
	updatePrimaryEntity(entity, isManualChange = true) {
		this.disableMerge = false;
		this.primaryEntity = entity.displayId;
		if (isManualChange) {
			this.manualChangedPrimary = isManualChange;
		}
	}

	findAndUpdatePrimaryEntity() {
		run.later(() => {
			const primaryEntity = this.args?.findPrimaryEntity?.(this.selectedEntities);
			primaryEntity && this.updatePrimaryEntity(primaryEntity, false);
		})
	}

	@action
	addEntity(entity) {
		this.disableMerge = false;
		this.manualChangedPrimary = false;

		// generic properties for merge entities
		let entityObject = {
			displayId: entity.display_id,
			subject: entity.subject,
			type: entity[`${this.config.module}_type`],
			requester: {
				name: entity.requester_name,
				vipUser: entity.vip_user
			},
			createdAt: this.moment.moment(entity.created_at)
		}

		if(this.currentAccount.isMultiWorkspaceMode){
			entityObject['workspace_id'] = entity.workspace_id;
			entityObject['workspace'] = this.store.peekRecord('workspace', entity.workspace_id);
		}

		this.selectedEntities.pushObject(entityObject);

		this.findAndUpdatePrimaryEntity();
		let content = this.intl.t('fs.common.merge_entities.ally_labels.added_entity', {
			entity: this.intl.moduleName(this.config.module),
			display_id: entity.displayId || entity.display_id,
			subject: entity.subject,
			requester_name: entity.requesterName || entity.requester_name,
			created_at: TimeUtil.getRelativeDateFromNow(entity.createdAt || entity.created_at, this.moment)
		});
		AllyUtils.announceInLiveRegion('#live-region-table-content', content);
	}

	@action
	movePrimaryToStart() {
		let entity = this.selectedEntities.findBy('displayId', this.primaryEntity);

		if(entity.displayId !== this.selectedEntities.firstObject.displayId) {
			this.selectedEntities.removeObject(entity);
			this.selectedEntities.unshiftObject(entity);
		}
	}

	@action
	handleNoteSave(type) {
		if(type === 'primary') {
			this.primaryNote = {
				...this.primaryNote,
				note: this.primaryNote.note?.string === undefined ? (this.primaryNote.custom ? this.primaryNote.prevNote : this.getNote('primary')) : this.primaryNote.note?.string,
				custom: true,
			}
			this.primaryNote.prevNote = this.primaryNote.note;
			this.showPrimaryNote = false;
		} else if(type === 'secondary') {
			this.secondaryNote = {
				...this.secondaryNote,
				note: this.secondaryNote.note?.string === undefined ? (this.secondaryNote.custom ? this.secondaryNote.prevNote : this.getNote('secondary')) : this.secondaryNote.note?.string,
				custom: true
			}
			this.secondaryNote.prevNote = this.secondaryNote.note;
			this.showSecondaryNote = false;
		}
	}

	@action
	handleNoteCancel(type) {
		if(type === 'primary') {
			this.primaryNote = {
				...this.primaryNote,
				note: this.primaryNote.custom ? this.primaryNote.prevNote : this.getNote('primary')
			}
			run.next(() => AllyUtils.focusToElement('.edit-primary-note'));
		} else if(type === 'secondary') {
			this.secondaryNote = {
				...this.secondaryNote,
				note: this.secondaryNote.custom ? this.secondaryNote.prevNote : this.getNote('secondary')
			}
			run.next(() => AllyUtils.focusToElement('.edit-secondary-note'));
		}
	}

	@action
	handleNoteEdit(type) {
		if(type === 'primary') {

			if(!this.primaryNote.custom && isEmpty(this.primaryNote.note.string)) {
				this.primaryNote = { ...this.primaryNote, note: this.getNote('primary') };
			}

			this.showPrimaryNote = true;
			this.showSecondaryNote = false;

		}	else {

			if(!this.secondaryNote.custom && isEmpty(this.secondaryNote.note.string)) {
				this.secondaryNote = { ...this.secondaryNote, note: this.getNote('secondary') };
			}

			this.showSecondaryNote = true;
			this.showPrimaryNote = false;
		}
	}

	@action
	showFinalMergeView() {
		this.primaryNote = { ...this.primaryNote, note: this.getNote('primary'), custom: false };
		this.secondaryNote = { ...this.secondaryNote, note: this.getNote('secondary'), custom: false };
		this.showMergeView = true;
		this.movePrimaryToStart();
		run.next(() => AllyUtils.focusToElement('.back-to-selection-view'));
	}

	@action
	focusTrigger() {
		AllyUtils.focusToElement(this.args.modalTriggerId);
	}

	@action
	setTooltipPosition(tooltipAttr) {
		let trigger = tooltipAttr.instance.reference;
		let content = tooltipAttr.instance.popper;
		let el = trigger?.querySelector('.entity-subject');

		let { top, left } = trigger.getBoundingClientRect();

		if(el && (el?.scrollWidth <= el?.offsetWidth)) {
			content.style.display = 'none';
		} else {
			content.style.left = `${left}px`;
			content.style.top = `${top + 15}px`;
			content.style.display = 'block';
		}
	}

	@(task(function* () {
		yield this.fetch.request(this.config.API.canMerge, {
			method: 'POST',
			body: {
				target: { [`${this.config.module}_id`]: this.primaryEntity },
				source: { [`${this.config.module}_ids`]: this.sourceIds }
			}
		}).then((res) => {

			// has atleast 1 target & >= 1 source entity
			let targetId = res.target[`${this.config.module}_id`];
			let sourceIds = res.source[`${this.config.module}_ids`];

			// show warning message, that some of the entities have been removed due to permission issue
			if(this.selectedEntities.length !== sourceIds.length + 1) {
				this.flashMessages.warning(this.intl.t('fs.common.merge_entities.removed_source', {
					module: this.intl.moduleName(this.config.module)
				}));
			}

			this.selectedEntities = A(this.selectedEntities.filter(entity => entity.displayId === targetId || sourceIds.includes(entity.displayId)));
			!this.manualChangedPrimary && this.findAndUpdatePrimaryEntity();

			this.showFinalMergeView();

		}).catch((e) => {

			if(e?.errors?.length) {

				this.disableMerge = true;
				// will handle 0/0, 0/1, 1/0 entities removed due to permission issue scenarios
				e.errors.forEach(error => {
					this.flashMessages.danger(error.message, { destroyOnClick: false });
				});

			} else {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			}

		});
	}).restartable())
	canMergeEntities;

	@(task(function* () {
		let primaryNote = this.primaryNote;
		let secondaryNote = this.secondaryNote;

		yield this.fetch.request(this.config.API.confirmMerge, {
			method: 'POST',
			body: {
				target: {
					[`${this.config.module}_id`]: this.primaryEntity,
					note: primaryNote.custom ? primaryNote.note : this.getNote('primary'),
					is_private: primaryNote.is_private
				},
				source: {
					[`${this.config.module}_ids`]: this.sourceIds,
					note: secondaryNote.custom ? secondaryNote.note : this.getNote('secondary'),
					is_private: secondaryNote.is_private
				}
			}
		}).then((res) => {

			let links = this.sourceLinks;
			let sourceIds = res.source[`${this.config.module}_ids`];

			if(sourceIds.length === 1) {
				const singleMergeMsg = appendAddnKeyBasedOnFlag('fs.common.merge_entities.complete_merge_single', this.actionsHandledInBG, '_shortly');
				this.flashMessages.success(htmlSafe(this.intl.t(singleMergeMsg, {
					module: this.intl.moduleName(this.config.module),
					link: links[0].toString(),
					target: this.targetLink
				})), { destroyOnClick: false });

			} else {
				const bulkMergeMsg = appendAddnKeyBasedOnFlag('fs.common.merge_entities.complete_merge_multiple', this.actionsHandledInBG, '_shortly');
				this.flashMessages.success(htmlSafe(this.intl.t(bulkMergeMsg, {
					modules: this.intl.moduleName(this.config.module, { plural: true }),
					module: this.intl.moduleName(this.config.module),
					links: links.slice(0, links.length - 1).toString(),
					link: links.slice(links.length - 1).toString(),
					target: this.targetLink
				})), { destroyOnClick: false });

			}
			this.args.resetSelectedEntities?.();
			// primaryEntity will be used for redirection in ticket details show transition after the merge.
			this.args.callback?.(this.primaryEntity);

			// close merge model
			this.args.updateModal('mergeEntitiesModal', false);

			if(!this.args.isShowPage) {
				AllyUtils.focusToElement(this.args.modalTriggerId);
				AllyUtils.announceInLiveRegion('#live-region-table-content', this.intl.t('fs.common.module_views.ally_labels.view_merged_entities', {
					module: this.intl.moduleName(this.config.module, { plural: true })
				}));
			}
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}).restartable())
	confirmMergeEntities;
}
