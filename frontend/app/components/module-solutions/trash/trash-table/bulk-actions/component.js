import Component from '@glimmer/component';
import { getOwner } from '@ember/application';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';

export default class ModuleSolutionsTrashTableBulkActionsComponent extends Component {
    @service fetch;
    @service intl;
    @service flashMessages;

    @tracked bulkRestoreModal = false;

    refreshCategoryList() {
        // After restore, refresh the categories list in the left sidebar (same as single restore).
        return getOwner(this).lookup('route:solutions')?.refresh();
    }

    @(task(function* (items) {
        if (!items?.length) {
            this.bulkRestoreModal = false;
            this.args.clearSelection?.();
            return;
        }
        const ids = items.map((item) => item?.id);

        try {
            const data = yield this.fetch.request(`solutions/articles/bulk_restore?ids=${ids}`, { method: 'PUT' });

            if (data?.success === 'partial') {
                if (data.success_count > 0) {
                    this.flashMessages.danger(this.intl.t('fs.solutions.trash.restore.bulk_article_partial_success', {
                        success_count: data.success_count,
                        total_count: data.total_count,
                    }));
                } else {
                    this.flashMessages.danger(this.intl.t('fs.solutions.trash.restore.restore_articles_failure'));
                }
            } else {
                this.flashMessages.success(this.intl.t('fs.solutions.actions.restored.bulk_articles', { count: items.length }));
            }

            this.args.clearSelection?.();
            yield this.refreshCategoryList();
            this.args.refreshTrashView?.();
            this.bulkRestoreModal = false;
        } catch {
            this.bulkRestoreModal = false;
            this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
        }
    }).drop()) restoreArticlesFromTrash;

    @action
    handleClose() {
        // If the modal is closed while restore is still running, the task's success path
        // (which calls clearSelection()) never runs. Clear the selection here so we don't
        // leave stale rows selected after the user dismisses the modal.
        if (this.restoreArticlesFromTrash.isRunning) {
            this.args.clearSelection();
        }
    }
}
