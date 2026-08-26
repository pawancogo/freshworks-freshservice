import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { filterBy } from '@ember/object/computed';
import { inject as service } from '@ember/service';
import { action } from "@ember/object";
import { task } from "ember-concurrency";
import { next } from '@ember/runloop';

const UNREAD_FILTER = "unread";
const ACTIVE_FILTER = "active";

export default class AnnouncementBannerComponent extends Component {
    @service store;

    @tracked unreadAnnouncement = [];
    @tracked selectedAnnouncement = null;
    @tracked currentIndex = 0;
    @tracked toggleModal = false;
    @tracked currentFilter = ACTIVE_FILTER;

    @filterBy('unreadAnnouncement', 'isRead', false) allUnread;

    get totalCount() {
        return this.allUnread.length;
    }

    get pageNum() {
        return this.currentIndex + 1;
    }

    constructor() {
        super(...arguments)
        
        this.fetchUnreadAnnouncement.perform();
    }

    @task(function*() {
        let queryParams = { state: UNREAD_FILTER, include: "user", per_page: 75 };
        let unreadData = yield this.store.query('announcement', queryParams);

        this.unreadAnnouncement = unreadData;

        // Uncaught Error: Assertion Failed: You attempted to update <freshservice@model:announcement::ember383:1>.active to "false", but it is being tracked by a tracking context, such as a template, computed property, or observer. 
        // In order to make sure the context updates properly, you must invalidate the property when updating it. You can mark the property as `@tracked`, or use `@ember/object#set` to do this.
        
        // It can happen that during dashboard change, there might be already active item in allUnread array at some index
        // Now when dashboard is switched, it results in two active unread announcement, breaking the UI (Makes it weird looking)
        // So We have to set it false before loading all unread announcment
        let previousActiveAnnouncements = this.allUnread.filterBy('active', true);
        previousActiveAnnouncements[previousActiveAnnouncements.length - 1]?.set('active', false);
        this.allUnread.length > 0 && this.allUnread.objectAt(this.currentIndex).set('active', true);
    }).restartable() fetchUnreadAnnouncement;

    @action
    handleMarkAsRead(model, index) {
        model.isRead = true;

        model.markAsRead().then(() => {
            this.currentIndex = (this.allUnread.length == index) ? 0 : index;

            this.allUnread.length && this.allUnread.objectAt(this.currentIndex).set('active', true);
        });
    }

    @action
    prevPageClick() {
        this.allUnread.objectAt(this.currentIndex).set('active', false);
        this.currentIndex = --this.currentIndex;

        if(this.currentIndex == -1) {
            this.currentIndex = this.allUnread.length - 1
        }

        this.allUnread.objectAt(this.currentIndex).set('active', true);

        next(() => {
            document.querySelector('.banner-text.active .banner-text-content')?.focus();
        });
    }

    @action
    nextPageClick() {
        this.allUnread.objectAt(this.currentIndex).set('active', false);
        this.currentIndex = ++this.currentIndex;

        if(this.currentIndex == this.allUnread.length) {
            this.currentIndex = 0
        }

        this.allUnread.objectAt(this.currentIndex).set('active', true);

        next(() => {
            document.querySelector('.banner-text.active .banner-text-content')?.focus();
        });
    }

    @action
    handleBannerTitleClick(announcement) {
        this.currentFilter = UNREAD_FILTER;
        this.toggleModal = true;
        this.selectedAnnouncement = announcement;
    }

    @action
    handleOnModelClose() {
        this.toggleModal = false;
        this.selectedAnnouncement = null;
        this.currentFilter = ACTIVE_FILTER;

        let allUnreadAnnouncements = this.store.peekAll('announcement').filterBy('isRead', false); 
        // While closing the side model, we need to reload the unread banner data to persist the live data
        if(this.unreadAnnouncement.length > allUnreadAnnouncements.length) {
            this.unreadAnnouncement = allUnreadAnnouncements;

            this.currentIndex = 0;
        }

        this.allUnread.length > 0 && this.allUnread.objectAt(this.currentIndex).set('active', true);

        next(() => {
            document.querySelector('.banner-text.active .banner-text-content')?.focus();
        });
    }

    @action
    handleModelButtonClick() {
        this.toggleModal = true;
    }
}