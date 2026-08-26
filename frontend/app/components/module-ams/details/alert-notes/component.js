import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { action, set } from "@ember/object";
import { A } from '@ember/array';
import TimeUtil from 'freshservice/utils/time-util';
import { URLS } from 'freshservice/constants/app-constants';

export default class ModuleAmsDetailsAlertNotesFormComponent extends Component {

  @service store;
  @service intl;
  @service fetch;
  @service moment;
  @service infinity;
  @service flashMessages;
  @service agentsGroups;
  @service currentUser;

  @tracked noteModalSchema = null;
  @tracked addEditModalActive = false;
  @tracked deleteModalActive = false;
  @tracked paginateAlertNotes = true;
  @tracked alertNoteModel = A([]);
  @tracked totalNoteCount = 0;


  get isAlertArchived() {
    return this.args.alert.archived;
  }

  get canPerformAlertNoteActions() {
    return this.currentUser.hasAbility('manage_alerts') && !this.isAlertArchived;
  }

  constructor() {
    super(...arguments);
    this.totalNoteCount = this.args.alert.notesCount;
    this.fetchNotesTask.perform();
  }

  @(task(function* (page = 1, per_page = 10) {
    const params = {
      alert_id: this.args.alert.id,
      perPage: per_page,
      startingPage: page,
    };
    this.alertNoteModel = yield this.infinity.model('alert-note', params);
    const forgottenAgentMap = {}
    let alertNote = null;
    for (alertNote of this.alertNoteModel.toArray()) {
      let imgURL = yield this.getAvatarUrl.perform(alertNote);
      let createdByName = this.getCreatedByName(alertNote.createdBy)
      set(alertNote, 'user', {id: alertNote.createdBy});
      set(alertNote, 'imageUrl', imgURL);
      set(alertNote, 'createdByName', createdByName);

      if(alertNote.createdByName == null) {
        forgottenAgentMap[alertNote.id] = alertNote.createdBy;
      }
    }
    let {
      current: currentPage,
      last: lastPage,
      total_count: totalCount
    } = this.alertNoteModel.meta;
    this.paginateAlertNotes = (currentPage != lastPage);
    this.totalNoteCount = totalCount;
    this.args?.onNotesCountUpdate(this.totalNoteCount);
    this.loadCreatedByName.perform(forgottenAgentMap);
  }).drop()) fetchNotesTask;

  //TODO: The Avatar URL fetching should be removed once handled inside in `<AppComponents::AvatarUser>`
  @(task(function* (alertNote) {
		return yield this.agentsGroups.getAvatarUrl.perform(alertNote.createdBy);
  }).enqueue()) getAvatarUrl;

  @(task(function* (forgottenAgentMap) {
    const forgottenUserIds = new Set(Object.values(forgottenAgentMap));
    yield this.agentsGroups.getForgottenUsers.perform([...forgottenUserIds]);

    for (const key in forgottenAgentMap) {
      const alertNote = this.store.peekRecord('alert-note', key);
      set(alertNote, 'createdByName', this.store.peekRecord('user', forgottenAgentMap[key]).displayName);
    }
  }).enqueue()) loadCreatedByName;

  @action
  loadMoreAlertNotes(alertNote) {
    alertNote._totalPages = alertNote.meta.last;
    this.paginateAlertNotes = alertNote.meta.current + 1 != alertNote.meta.last
    const forgottenAgentMap = {}
    this.infinity.infinityLoad(alertNote).then(async (notes) => {
      if(notes && notes.length) {
        let note = null;
        for (note of notes.toArray()) {
          let url = await this.getAvatarUrl.perform(note);
          let createdByName = this.getCreatedByName(note.createdBy)
          set(note, 'user', {id: note.createdBy});
          set(note, 'imageUrl', url);
          set(note, 'createdByName', createdByName);

          if(note.createdByName === null) {
            forgottenAgentMap[note.id] = note.createdBy;
          }
        }
        this.loadCreatedByName.perform(forgottenAgentMap);
      }
    });
  }

  @action
  toggleAddNoteModal() {
    this.noteModalSchema = this.store.createRecord('alertNote');
    this.addEditModalActive = true;
  }

  @action
  relativeCreatedAt(createdNoteAt) {
    return createdNoteAt ? TimeUtil.getRelativeDateFromNow(createdNoteAt, this.moment) : null;
  }

  @action
  getUserUrl(alertNote) {
    return this.intl.formatMessage(URLS.USER_PROFILE_URL, {user: alertNote.createdBy});
  }

  @action
  toggleEditNoteModal(alertNote) {
    this.noteModalSchema = this.store.peekRecord('alertNote', alertNote.id);
    this.addEditModalActive = true;
  }

  @action
  closeNoteModal(reloadList) {
    this.addEditModalActive = false;
    if(reloadList){
      this.fetchNotesTask.perform();
    }
  }

  @action
  deleteNoteModal(alertNote) {
    this.noteModalSchema = alertNote;
    this.deleteModalActive = true;
  }

  @action
  destroyAlertNote() {
    this.note = this.store.peekRecord('alertNote', this.noteModalSchema.id);
    this.note.destroyRecord({
      adapterOptions: {
        alert_id: this.noteModalSchema.alertId,
      }
    }).then(() => {
      this.deleteModalActive = false;
      this.noteModalSchema = null;
      this.fetchNotesTask.perform();
      this.flashMessages.success(this.intl.t('fs.ams.notes.delete_note_success'));
    }).catch(() => {
      this.flashMessages.danger(this.intl.t('fs.ams.notes.delete_note_failure'));
    })
  }

  getCreatedByName(createdBy) {
    return this.agentsGroups.getAgent(createdBy)?.displayName ||
      this.store.peekRecord('user', createdBy)?.displayName;
  }
}
