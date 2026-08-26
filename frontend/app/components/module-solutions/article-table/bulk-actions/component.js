import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { getOwner } from '@ember/application';
import { set, setProperties, action } from '@ember/object';
import { A as emberArray } from '@ember/array';
import ENV from 'freshservice/config/environment';
import translatePaths from 'freshservice/utils/translate-path-value';
import { groupOptionsByWorkspace } from 'freshservice/utils/workspace';
import { WORKSPACE_STATES } from 'freshservice/constants/workspace/common';
import { tracked } from '@glimmer/tracking';

// POJO validator for author model
class authorModel {
  @tracked userId;
  hasDirtyAttributes = true
}

class statusModel {
  status = '1';
  folderId;
  hasDirtyAttributes = true
}

class folderModel {
  @tracked folderId;
  hasDirtyAttributes = true
}

const STATUS_VALUES = [
  { id: "1", value: 'fs.common.draft' },
  { id: "2", value: 'fs.common.published' }
];

const ARTICLE_STATUSES = {
  draft: '1',
  published: '2'
};

const agentAutocomplete = ENV.environment === 'development' ? `${ENV.APP.hostURL}/search/autocomplete/agents` : '/search/autocomplete/agents';
const bulkUpdateAuthor = "solutions/articles/bulk_update_author";
const bulkUpdateStatus = "solutions/articles/bulk_update_status";


export default class ModuleSolutionsArticleTableBulkActionsComponent extends Component {
  @service router;
  @service fetch;
  @service solutions;
  @service intl;
  @service store;
  @service currentAccount;
  @service currentUser;
  @service flashMessages;

  @tracked authorModel = new authorModel();
  @tracked statusModel = new statusModel();
  @tracked folderModel = new folderModel();
  @tracked agentAutocomplete = agentAutocomplete;
  @tracked bulkUpdateAuthor;
  @tracked showInActiveFolderWarning = false;
  @tracked showStatusChangeFolderField = false;
  @tracked showInActiveStatusWarning = false;
  @tracked disableStatusConfirmButton = false;
  draftWsWarningConfig = {};

  get folderAutocomplete() {
    return `${this.fetch.host}solutions/folders/autocomplete?associate_workspace=true`;
  }

  get hasDataRecovery() {
		return this.currentAccount.hasTempFeature('er_solution_soft_delete');
	}

  constructor() {
    super(...arguments);

    const overrideFolderSearchResults = (folders, workspaces) => {
      folders = folders.filter(folder => workspaces.includes(folder.workspace.id));
      return this.currentAccount.isMultiWorkspaceMode ? emberArray(groupOptionsByWorkspace(folders)) : emberArray(folders);
    };

    setProperties(this, {
      authorModel: new authorModel(),
      folderModel: new folderModel(),
      statusModel: new statusModel(),
      statusValues: translatePaths(STATUS_VALUES, this.intl),
      workspaces: this.currentUser.userData.privileged_workspaces?.publish_solution || [],
      activeWorkspaces: this.currentUser.getPrivilegedWorkspaces('publish_solution', false, false).map(ws => +ws.id),
      moveFolderFieldActions: {
        folderId: {
          overrideSearchResults: (property, folders) => overrideFolderSearchResults(folders, this.workspaces)
        }
      },
      changeStatusFolderFieldActions: {
        folderId: {
          overrideSearchResults: (property, folders) => overrideFolderSearchResults(folders, this.activeWorkspaces)
        }
      }
    });
  }

  reloadPage() {
    if(this.router.currentRouteName) {
      getOwner(this).lookup(`route:${this.router.currentRouteName}`).refresh();
    }
  }

  get disableAuthorConfirmButton() {
    return !this.authorModel.userId;
  }

  get selectedRows() {
    return this.args.selectedRows;
  }

  get disableFolderConfirmButton() {
    return !this.folderModel.folderId;
  }

  @(task(function* (model, _authorModel) {
    let selectedRows = this.selectedRows;
    let ids = selectedRows.map((obj) => parseInt(obj.get('id')));

    let requestPayload = {
      ids,
      "user_id": _authorModel.userId
    };

    yield this.fetch.request(bulkUpdateAuthor, {
      method: 'PUT',
      body: requestPayload
    }).then(data => {
      if(data.success === "partial") {
        let error_msg = '';

        if(data.unprivileged_count > 0){
          error_msg = this.intl.t('fs.solutions.bulk_actions.update_author_name_failure_reason', {
            unprivileged_count: data.unprivileged_count
          });
        }

        if(data.failed_count > 0){
          error_msg += this.intl.t('fs.solutions.bulk_actions.generic_failure_reason', {
            failed_count: data.failed_count
          });
        }

        if(data.success_count > 0) {
          error_msg += this.intl.t('fs.solutions.bulk_actions.partially_updated_author', {
            success_count: data.success_count,
            total_count: data.total_count
          });

          this.flashMessages.danger(error_msg);
        } else {
          this.flashMessages.danger(this.intl.t('fs.solutions.bulk_actions.update_author_failed'))
        }

      } else {
        this.flashMessages.success(this.intl.t('fs.solutions.bulk_actions.update_author_success'));
      }

      set(this, 'changeAuthorModal', false);

      this.reloadPage();
    }).catch((error) => {

      if(error && error.code === 'no_publish_solution_privilege') {
        this.flashMessages.danger(error.message);
      } else {
        this.flashMessages.danger(this.intl.t(`fs.solutions.bulk_actions.${error.code}`));
      }

      set(this, 'changeAuthorModal', false);

			this.args.clearSettings();
    })
  }).drop()) updateAuthor;

  @(task(function* (model, _statusModel) {
    let selectedRows = this.selectedRows;
    let ids = selectedRows.map((obj) => parseInt(obj.get('id')));

    let requestPayload = {
      ids,
      "status": parseInt(_statusModel.status)
    };
    if (_statusModel.folderId) {
      requestPayload['folder_id'] = parseInt(_statusModel.folderId);
    }

    yield this.fetch.request(bulkUpdateStatus, {
      method: 'PUT',
      body: requestPayload
    }).then(data => {
      if(data.success === "partial") {
        let error_msg = ''

        if(data.unprivileged_count > 0) {
          error_msg = this.intl.t('fs.solutions.bulk_actions.update_status_failure_reason', {
            unprivileged_count: data.unprivileged_count
          });
        }

        if(data.failed_count > 0) {
          error_msg += this.intl.t('fs.solutions.bulk_actions.generic_failure_reason', {
            failed_count: data.failed_count
          });
        }

        if(data.success_count > 0) {
          error_msg += this.intl.t('fs.solutions.bulk_actions.partially_updated_status', {
            success_count: data.success_count,
            total_count: data.total_count
          });

          this.flashMessages.danger(error_msg);
        } else {
          this.flashMessages.danger(this.intl.t('fs.solutions.bulk_actions.update_status_failed'))
        }

      } else {
        this.flashMessages.success(this.intl.t('fs.solutions.bulk_actions.update_status_success'));
      }
      set(this, 'changeStatusModal', false);

      this.reloadPage();
    }).catch((error) => {
      this.flashMessages.danger(this.intl.t(`fs.solutions.bulk_actions.${error.message}`));
      set(this, 'changeStatusModal', false);

			this.args.clearSettings();
    })
  }).drop()) updateStatus;

  @(task(function* (model, _folderModel) {
    let selectedRows = this.selectedRows;
    let ids = selectedRows.map((obj) => parseInt(obj.get('id')));

    let requestPayload = {
      ids,
      "folder_id": parseInt(_folderModel.folderId)
    };

    yield this.fetch.request('solutions/articles/bulk_update_folder', {
      method: 'PUT',
      body: requestPayload
    }).then(data => {
      if(data.success === "partial") {
        let error_msg = ''

        if(data.unprivileged_count > 0) {
          error_msg = this.intl.t('fs.solutions.bulk_actions.update_folder_failure_reason', {
            unprivileged_count: data.unprivileged_count
          });
        }

        if(data.failed_count > 0) {
          error_msg += this.intl.t('fs.solutions.bulk_actions.generic_failure_reason', {
            failed_count: data.failed_count
          });
        }

        if(data.success_count > 0) {
          error_msg += this.intl.t('fs.solutions.bulk_actions.partially_updated_folder', {
            success_count: data.success_count,
            total_count: data.total_count
          });

          this.flashMessages.danger(error_msg);
        } else {
          this.flashMessages.danger(this.intl.t('fs.solutions.bulk_actions.update_folder_failed'))
        }

      } else {
        this.flashMessages.success(this.intl.t('fs.solutions.bulk_actions.update_folder_success'));
      }

      set(this, 'changeFolderModal', false);

      this.reloadPage();
    }).catch((error) => {
      this.flashMessages.danger(this.intl.t(`fs.solutions.bulk_actions.${error.message}`));
      set(this, 'changeFolderModal', false);

			this.args.clearSettings();
    })
  }).drop()) updateFolder;

  @(task(function* (folderId, warning) {
    let folder = yield this.store.peekRecord('folder', folderId);
    if (!folder) {
      folder = yield this.store.findRecord('folder', folderId);
    }
    if (folder.workspace.get('state') !== WORKSPACE_STATES.ACTIVE) {
      set(this, warning, true);
    }
  }).drop()) setInactiveWarning;

  @(task(function* () {
    let folder, index, selectedRows = this.selectedRows;
    for(index = 0; index < selectedRows.length; index++) {
      folder = yield selectedRows[index].get('folder');
      if (folder.defaultFolder) {
        set(this, 'showStatusChangeFolderField', true);
        return;
      }
    }
  }).drop()) setFolderFieldVisibility;

  setInactiveStatusWarning() {
    let selectedRows = this.selectedRows;
    if (selectedRows) {
      let draftWsArticles = selectedRows.filter(article => {
        return article.get('category')?.get('workspace')?.get('state') === WORKSPACE_STATES.DRAFT
      });
      if (draftWsArticles.length) {
        set(this, 'showInActiveStatusWarning', true);
        this.setDraftWsWarningConfig();
      }
    }
  }

  setDraftWsWarningConfig() {
      let isAllArticle = this.router.currentRouteName === 'solutions.index.all_articles';
      let draftWsWarningConfig = {
        icon: isAllArticle ? 'warning-circle' : 'info-circle',
        type: isAllArticle ? 'warning' : 'info',
        message: isAllArticle ? 
          this.intl.t('fs.solutions.bulk_actions.bulk_action_change_status_all_ws_warning') : 
          this.intl.t('fs.solutions.bulk_actions.bulk_action_change_status_ws_warning_setup', { workspace: this.selectedRows[0].get('category')?.get('workspace')?.get('name') })
      };
      set(this, 'draftWsWarningConfig', draftWsWarningConfig);
  }

  @action
  moveArticlesToTrash() {
    let selectedRows = this.selectedRows;
    let ids = selectedRows.map((obj) => parseInt(obj.get('id')));

    const partially_moved_to_trash = this.hasDataRecovery ? 'partially_moved_to_trash' : 'partially_deleted';
    const move_to_trash_articles_failure = this.hasDataRecovery ? 'move_to_trash_articles_failure' : 'delete_articles_failure';
    const move_to_trash_articles_success = this.hasDataRecovery ? 'move_to_trash_articles_success' : 'delete_articles_success';

    this.fetch.request(`solutions/articles/bulk_delete?ids=${ids}`, {
      method: 'DELETE'
    }).then(data => {
      if(data.success === "partial") {

        if(data.success_count > 0) {
          this.flashMessages.danger(this.intl.t(`fs.solutions.bulk_actions.${partially_moved_to_trash}`, {
            success_count: data.success_count,
            total_count: data.total_count,
            unprivileged_count: data.unprivileged_count
          }));
        } else {
          this.flashMessages.danger(this.intl.t(`fs.solutions.bulk_actions.${move_to_trash_articles_failure}`));
        }

      } else {
        if(this.hasDataRecovery) {
          this.flashMessages.success(this.intl.t(`fs.solutions.bulk_actions.${move_to_trash_articles_success}`, {count: selectedRows.length}));
        } else {
          this.flashMessages.success(this.intl.t(`fs.solutions.bulk_actions.${move_to_trash_articles_success}`));
        }
        this.args?.onBulkDeleteSuccess?.();
      }

      set(this, 'moveArticleToTrashModal', false);

      this.reloadPage();
    }).catch((error) => {
      this.flashMessages.danger(this.intl.t(`fs.solutions.bulk_actions.${error.message}`));
      set(this, 'moveArticleToTrashModal', false);

			this.args.clearSettings();
    })
  }

  @action
  cancelAction(model, type) {
    switch(type) {
      case 'changeStatus':
        setProperties(this, {
          showInActiveStatusWarning: false,
          showStatusChangeFolderField: false
        });
        setProperties(model, {
          status: ARTICLE_STATUSES.draft,
          folderId: ''
        });
      break;
      case 'changeFolder':
        set(this, 'showInActiveFolderWarning', false);
        set(model, 'folderId', '');
      break;
      case 'changeAuthor':
        set(model, 'userId', '');
      break;
    }
  }

  @action
  showChangeStatusModal() {
    set(this, 'changeStatusModal', true);
    set(this, 'disableStatusConfirmButton', false);
    this.setFolderFieldVisibility.perform();
    this.setInactiveStatusWarning();
  }

  @action
  changeStatusModelChange(model, propertyName, value) {
    set(this, 'showInActiveStatusWarning', false);
    set(model, propertyName, value);
    if (propertyName === 'status') {
      if (value === ARTICLE_STATUSES.draft) {
        set(model, 'folderId', '');
        set(this, 'disableStatusConfirmButton', false);
      } else {
        this.setInactiveStatusWarning();
        if (this.showStatusChangeFolderField && !model.folderId) {
          set(this, 'disableStatusConfirmButton', true);
        }
      }
    } else if (propertyName === 'folderId') {
      this.setInactiveWarning.perform(value, 'showInActiveStatusWarning');
      set(this, 'disableStatusConfirmButton', false);
    }
  }

  @action
  folderChange(model, propertyName, value) {
    set(this, 'showInActiveFolderWarning', false);
    set(model, propertyName, value);
    this.setInactiveWarning.perform(value, 'showInActiveFolderWarning');
  }
}
