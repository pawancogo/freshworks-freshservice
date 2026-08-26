import Component from '@glimmer/component';

import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { action, get } from "@ember/object";
import { inject as service } from '@ember/service';
import { run } from '@ember/runloop';

import InfinityModel from 'ember-infinity/lib/infinity-model';
import { MarketplaceConstants, isMkpSupported } from 'freshservice/constants/marketplace-util';

const FocusType = {
	add: 'add',
	edit: 'edit',
	delete: 'delete',
}

const ExtendedNoteInfinityModel = InfinityModel.extend({
	canLoadMore: true,
	afterInfinityModel(notes) {
		this.canLoadMore = notes.meta.has_next;
	},
	buildParams() {
		let params = this._super(...arguments);
		const offset = get(this, 'length');
		if (offset) {
			params['offset'] = offset;
		}
		params['page'] = 1;
		return params;
	}
});

export default class UiComponentsCommonModuleTabsNotesComponent extends Component {
	modelIndex = null;

	@service intl;
	@service store;
	@service flashMessages;
	@service infinity;
	@service marketplaceAdapter;

	@tracked model;
	@tracked actionType;
	@tracked createUpdateModal = false;
	@tracked deleteEntityModal = false;

	@tracked notesInfinityModel = null;

	constructor() {
		super(...arguments);
		this.fetchNotes.perform();
	}

	get parentModel() {
		return this.args.parentModel;
	}

	get parentModelConfig() {
		return {
			moduleName: this.parentModel.constructor.modelName,
			id: this.parentModel.id
		}
	}

	get notes() {
		return this.notesInfinityModel;
	}

	set notes(notes) {
		this.notesInfinityModel = notes;
	}

	@action
	openNotesFormModal() {
		if (this.args.options.openEditorType === 'notes') {
			this.noteAction('new');
			this.args.options.resetEditorType();
		}
	}

	@action
	noteAction(type, model) {
		this.actionType = type;
		switch(type) {
			case 'new':
				this.model = this.store.createRecord('note');
				this.createUpdateModal = true;
				break;
			case 'edit':
				this.model = model;
				this.modelIndex = this.notes.indexOf(model);
				this.createUpdateModal = true;
				break;
			case 'delete':
				this.model = model;
				this.modelIndex = this.notes.indexOf(model);
				this.deleteEntityModal = true;
				break;
		}
	}

	@action
	noteSaved(model) {
		if (this.modelIndex === null) { // new note
			this.notes = this.infinity.unshiftObjects(this.notes, [model]);
			this.args.updateTabCount(1);
			this.handleFocus(null, FocusType.add);

			let moduleName = this.args.config.module; // Ticket, Change
			if(isMkpSupported(moduleName)) {
				let page = moduleName; // NewChange, Change, Ticket, NewTicket
				this.marketplaceAdapter.publishEvent({ type: MarketplaceConstants.eventMap[page]['submitNote']});
			}
		} else { // edit note
			this.notes.replace(this.modelIndex, 1, [model]);
			this.handleFocus(this.modelIndex, FocusType.edit);
		}
		this.modelIndex = null;
		this.createUpdateModal = false;
	}

	@task(function* () {
		try {
			let res = yield this.model.destroyRecord({ adapterOptions: this.parentModelConfig });
			if(res) {
				this.deleteEntityModal = false;
				this.removeTaskFromList(this.model.id)
				this.args.updateTabCount(-1);
				this.flashMessages.success(this.intl.t('fs.common.modules.notes.deleted'));
				if ((this.modelIndex - 1) >= 0) {
					this.handleFocus(this.modelIndex - 1, FocusType.delete);
				} else {
					// blank state ui will render, then we will focus
					run.next(() => this.handleFocus(null, FocusType.add));
				}

				this.model = null;
				this.modelIndex = null;
			}
		} catch(e) {
			this.model?.rollbackAttributes?.();
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop() deleteNote;

	async removeTaskFromList(noteId){
		const updatedModel = this.notes.without(this.notes.findBy('id', noteId));
		this.infinity.replace(this.notes, updatedModel);
	}

	handleFocus(id, btnType) {
		let noPrefixBtnTypes = [FocusType.add];

		let prefix = `[aria-posinset="${id + 1}"]`; // increment by 1 as count start from 1 in dom.
		if (noPrefixBtnTypes.includes(btnType)) {
			prefix = '';
		}

		this.componentElem.querySelector(`${prefix} .${btnType}-note-btn`)?.focus({focusVisible: true});
	}

	@action
	onInit(elem) {
		this.args.shortcutCallback?.('notes');
		this.componentElem = elem;
	}

	@action
	formModelCloseFocusHandle() {
		if(this.modelIndex !== null) {
			this.handleFocus(this.modelIndex, FocusType.edit)
		} else if (this.model?.isNew) {
			this.handleFocus(null, FocusType.add)
		}

		this.model.rollbackAttributes();
		this.model = null;
		this.modelIndex = null;
		this.createUpdateModal = false;
	}

	@action
	deleteModelCloseFocusAction() {
		this.handleFocus(this.modelIndex, FocusType.delete);
		this.model = null;
		this.modelIndex = null;
	}

	@task(function* () {
		try {
			let params = {
				adapterOptions: this.parentModelConfig,
				startingPage: 1,
				perPage: 30,
				include: 'user'
			};

			this.notes = yield this.infinity.model('note', params, ExtendedNoteInfinityModel);
		} catch(e) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop() fetchNotes;

	@action
	async loadMoreNotes(noteInfinityModel) {
		if(noteInfinityModel.canLoadMore) {
			await this.infinity.infinityLoad(noteInfinityModel);
		}
	}

	@action
	deleteAttachment(id, attachmentType, targetFile) {
		let note = this.store.peekRecord('note', id);
		note[attachmentType] && note[attachmentType].removeObject(targetFile);
	}
}
