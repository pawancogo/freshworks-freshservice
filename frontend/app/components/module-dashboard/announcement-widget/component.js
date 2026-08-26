import Component from '@glimmer/component';
import { action } from "@ember/object";
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { next } from '@ember/runloop';
import { task } from "ember-concurrency";
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class AnnouncementWidgetComponent extends Component {
    @service intl;
    @service store;
    @service fetch;
    @service infinity;
    @service flashMessages;
    @service currentAccount;
    @service currentUser;

		@tracked announcementIncludeFields = 'user,group,department,agent_group';

    @tracked page = this.args.page || 1;
    @tracked loadMorePage = 1;
    @tracked showForm = false;
    @tracked toggleModal = true;
    @tracked closeSideModel = false;
    @tracked showDetails = false;
    @tracked announcements = null;
    @tracked currentFilter = "active";
    @tracked showDeletePopup = false;
    @tracked showUnsavedPopup = false;
    @tracked selectedAnnouncement = null;
    // This argument will be use only for the Email and recent activities.
    // Those are external links, will pass the announcement ID.
    @tracked externalSourceId = this.args.externalSourceId;

    // NOTE: For unread announcement alone we are paginatin it from the local ember store data due to
    // backend constrains while getting the paginated data with PER_PAGE = 1 & PAGE = ?.
    get allUnreadAnnouncement() {
        return this.store.peekAll('announcement').filterBy('isRead', false);
    }

    get isModernPage() {
        return window.mode === 'modern-ui';
    }

    get nextPageDisabled() {
        return (this.page > this.metaTotalItem - 1);
    }

    @extendForMSP(EXTENSION_TYPE.PARENT)
    get canCreateAnnouncement() {
        return this.currentUser.hasAbilities(['create_announcements']);
    }

    get metaTotalItem() {
        return (this.currentFilter == "unread" && this.args.totalItems) ||
        (this.announcements && this.announcements.meta && this.announcements.meta.total_items);
    }

    get modelHasDirtyAttributes() {
        let model = this.selectedAnnouncement;
        let changedAttributes = model.changedAttributes();

        return model && model.hasDirtyAttributes && Object.keys(changedAttributes).length > 0;
    }

    get bannerFilter() {
        return this.args.bannerFilter;
    }

    get modalBodyClass() {
        return this.showForm ? 'multi-step-form-modal-body' :  '';
    }

    constructor() {
        super(...arguments);

        if(this.bannerFilter == "unread") {
            this.currentFilter = this.bannerFilter;

            this.fetchCurrentAnnouncement();

            this.showDetails = true;
        } else if(this.externalSourceId) {
            // This scenario will happens only from the workspace publish
            if (this.externalSourceId == 'new') {
                this.handleNewAnnouncementClick();
            } else {
                // This scenario will happens only from the Recent activity & Email link
                this.fetchCurrentAnnouncement();
                this.showDetails = true;
            }
        } else {
            this.fetchInfinityModelAnnouncements.perform();
        }
    }

    @(task(function*() {
		let queryParams = {
            perPage: 10,
            startingPage: 1,
            countParam: 'meta.total_items',
            state: this.currentFilter,
            include: this.announcementIncludeFields
        };

        let announcements = yield this.infinity.model('announcement', queryParams);
        this.announcements = announcements;
    }).restartable()) fetchInfinityModelAnnouncements;

    async fetchCurrentAnnouncement() {
        if(this.externalSourceId) {
            let announcement = await this.store.findRecord('announcement', this.externalSourceId).catch((e) => {
                let error = e.errors[0];

                if(error.status == "404") {
                    return { error : e.errors[0] };
                }
            });

            this.selectedAnnouncement = announcement;
        } else if(this.currentFilter != "unread") {
            let queryParams = { state: this.currentFilter, page: this.page, per_page: 1, include: this.announcementIncludeFields };
            let announcemets = await this.store.query('announcement', queryParams);

            // TODO: Need to revisit this code.
            this.selectedAnnouncement = this.store.peekRecord('announcement', announcemets.content.get(0).id);
        } else {
            this.selectedAnnouncement = this.allUnreadAnnouncement.objectAt((this.page - 1));
        }
    }

    @action
    handleBottomFocus() {
        next(() => {
            document.querySelector('.inline-dialog-box-overlay .focus-indicator-bottom').focus();
        });
    }

    @action
    handleTopFocusForOverlay() {
        next(() => {
            document.querySelector('.inline-dialog-box-overlay button:last-child').focus();
        });
    }

    @action
    handleBottomFocusForOverlay() {
        next(() => {
            document.querySelector('.inline-dialog-box-overlay button:first-child').focus();
        });
    }

    @action
    onFilterUpdate(filter, dropdown) {
        this.currentFilter = filter;

        // clear the announcements after filter change
				this.infinity.infinityModels.removeObject(this.announcements);
        this.announcements = null;

        this.fetchInfinityModelAnnouncements.perform();

        dropdown && dropdown.actions.close();
    }

    @action
	handleNewAnnouncementClick() {
		this.showForm = true;
        this.selectedAnnouncement = this.store.createRecord('announcement');
	}

    @action
    handleOnCardClick(announcement, index) {
        this.showDetails = true;
        this.selectedAnnouncement = announcement;
        this.page = index + 1;
    }

    @action
    handleOnEditClick(announcement, ev) {
        ev && ev.stopPropagation();

        this.showDetails = false;
        this.showForm = true;

        this.selectedAnnouncement = announcement || this.selectedAnnouncement;
    }

    @action
    handleOnDeleteClick(announcement, ev) {
        ev && ev.stopPropagation();

        this.showDeletePopup = true;
        this.selectedAnnouncement = announcement || this.selectedAnnouncement;

        this.handleBottomFocus();
    }

    @action
    handleBack() {
        if(this.currentFilter != "unread" && !this.externalSourceId) {
            let { isNew } = this.selectedAnnouncement;
            // Here we are cehcking the showDetails for safer case, because we are doing the
            // mark as read in the show page. so the model will get dirty.
            if(this.modelHasDirtyAttributes && !this.showDetails) {
                this.showUnsavedPopup = true;
                this.closeSideModel = false;

                this.handleBottomFocus();
            } else {
                this.showForm = false;
                this.showDetails = false;

                if(isNew) {
                    this.selectedAnnouncement.deleteRecord();
                } else {
                    this.selectedAnnouncement = null;
                }
            }
        } else {
            this.onFilterUpdate('active');

            this.externalSourceId = null;
            this.showDetails = false;
        }
    }

    @action
    formSuccessCallback(announcement, isNewAnnouncement) {
        this.selectedAnnouncement = announcement;

				let canPrependAnnouncement = isNewAnnouncement && (this.currentFilter === 'all' || this.selectedAnnouncement.state === this.currentFilter);

				if(canPrependAnnouncement) {
					/**
					 **The infinity service is used throughout the product, and the latest model that was fetched will always be available at the end.
					**Additionally, only the latest announcement model that was fetched is being used.
					**Therefore, we can obtain the latest object from the infinityModels by looking at the last position
				 */
					let infinityModelInstent = this.infinity.get('infinityModels').lastObject;
					if(infinityModelInstent) {
						this.infinity.unshiftObjects(infinityModelInstent, [announcement]);
					}
				}

        this.showDetails = true;
        this.showForm = false;

        // This scenario is wired case. While updating the announcement, if the resend popup has appeared
        // at the time when we click the side model close button, behing the resend popup the unsaved popup has
        // opened. So for the safer side, we are destroying the unsaved popup once the form get success.
        this.showUnsavedPopup = false;
    }

    @action
    prevPageClick() {
        this.page = --this.page;

        if(this.page >= 1) {
            this.fetchCurrentAnnouncement();
        }
    }

    @action
    nextPageClick() {
        this.page = ++this.page;

        if(this.page <= this.metaTotalItem) {
            this.fetchCurrentAnnouncement();
        }
    }

    @action
    handleUnsavedDialogCancel() {
        this.showUnsavedPopup = false;
    }

    @action
    handleUnsavedDialogProceed() {
        this.selectedAnnouncement.rollbackAttributes();
        this.showUnsavedPopup = false;
        this.showForm = false;

        if(this.closeSideModel) {
            this.args.onModelClose?.();
        }
    }

    @action
    handleDeleteDialogCancel() {
        this.showDeletePopup = false;
    }

    @action
    handleDeleteDialogSave() {
        this.selectedAnnouncement.destroyRecord().then(() => {
            this.showDetails = false;
            this.showForm = false;
            this.showDeletePopup = false;
            const filterToLoad = this.currentFilter === 'unread' ? 'active' : this.currentFilter;

            this.onFilterUpdate(filterToLoad);

            this.flashMessages.success(this.intl.t('fs.dashboard.announcements.deleted_message'));
        });
    }

    @action
    handleOnModalClose() {
        if(this.showForm) {
            this.toggleModal = true;

            if(this.modelHasDirtyAttributes) {
                this.showUnsavedPopup = true;
                this.closeSideModel = true;

                this.handleBottomFocus();
            } else {
                this.showForm = false;
                this.args.onModelClose?.();
            }
        } else {
            this.args.onModelClose && this.args.onModelClose();
        }
    }

    @action
    handleEmptyStateClick() {
        if(this.currentFilter == "all") {
            this.handleNewAnnouncementClick();
        } else {
            this.onFilterUpdate('all');
        }
    }

		willDestroy() {
			super.willDestroy(...arguments);
			this.infinity.infinityModels.removeObject(this.announcements);
		}
}
