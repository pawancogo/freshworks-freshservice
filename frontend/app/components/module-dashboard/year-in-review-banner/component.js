import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { run } from '@ember/runloop';
import { storageFor } from 'ember-local-storage';
import injectScripts from 'freshservice/utils/inject-scripts';
import { SCRIPTS } from 'freshservice/constants/injected-scripts';
import { IDM_PLAYER_DIV_ID, YIR_VIDEO_PLAYER_CLASS, IDOMOO_JS_URL } from 'freshservice/constants/dashboard/video-banner';
//TODO: We have to pass previous year value as param for the banner strings to avoid the issue which is banner text shows the previous year translated key explicitly contains '2022' in other languages.
export default class YearInReviewBannerComponent extends Component {
    @service currentUser;
    @service currentAccount;
    @service intl;
    @service flashMessages;

    @storageFor('dashboard') dashboardLocalStorage;

    localStoreKey = `${this.currentUser.userId}::${this.currentAccount.id}::isYIRBannerDismissed`;

    @tracked showYirBanner;
    @tracked showVideoPlayer;
    @tracked downloadProgress = 0;
    @tracked showRemoveConfirmation = false;

    get yirVideoUrl() {
        return this.currentUser.yirVideoUrl;
    }

    playerOptions = {
        interactive: true,
        src: this.yirVideoUrl,
        fluid_mode: true,
        autoplay: true,
        remove_gif: true,
        share_button: {
            copy: true,
            download: false,
            mail: false,
            whatsapp: false,
            twitter: false
        }
    };

    constructor() {
        super(...arguments);
        const isDismissed = JSON.parse(
            this.dashboardLocalStorage.get(this.localStoreKey) || false
        );
        this.showYirBanner = !isDismissed && ((this.yirVideoUrl) ? true : false);
        this.loadIdmScript();
    }

    @action
    handleWatchVideo() {
        this.showVideoPlayer = true;
        run.later(() => {
            this.createPlayerElement();
            this.initPlayer();
        }, 100);
    }

    loadIdmScript() {
        injectScripts({
            src: IDOMOO_JS_URL,
            id: SCRIPTS.idomoojs,
        });
    }

    // Required because href with download attribute just plays the video, it doesn't download it
    @action
    downloadVideo(filename) {
        let request = new XMLHttpRequest();
        request.responseType = "blob";
        request.open("get", this.yirVideoUrl, true);
        request.send();

        request.onreadystatechange = function () {
            if (this.readyState == 4 && this.status == 200) {
                let imageURL = window.URL.createObjectURL(this.response);
                let anchor = document.createElement("a");
                anchor.href = imageURL;
                anchor.download = filename;
                document.body.appendChild(anchor);
                anchor.click();
            }
        };

        request.onprogress = function (e) {
            let percent_complete = Math.floor((e.loaded / e.total) * 100);
            this.downloadProgress = percent_complete;
        }.bind(this);

        request.onloadend = function () {
            this.downloadProgress = 0;
        }.bind(this);
    }

    @action
    closeBanner() {
        this.showRemoveConfirmation = true;
    }

    @action
    removeYIRBanner() {
        this.dashboardLocalStorage.set(this.localStoreKey, JSON.stringify(true));
        this.showYirBanner = false;
        this.showRemoveConfirmation = false;
    }

    createPlayerElement() {
        const playerContainer = document.querySelector(YIR_VIDEO_PLAYER_CLASS);
        if (playerContainer && !document.getElementById(IDM_PLAYER_DIV_ID)) {
            // Create player element following the HTML structure provided
            const playerDiv = document.createElement('div');
            playerDiv.id = IDM_PLAYER_DIV_ID;
            playerContainer.appendChild(playerDiv);
        }
    }

    initPlayer() {
        if (!window.idmPlayerCreate) { return }
        const playerElement = document.getElementById(IDM_PLAYER_DIV_ID);
        if (!playerElement) { return }
        window.idm_player?.dispose?.();
        try {
            window.idmPlayerCreate(this.playerOptions, IDM_PLAYER_DIV_ID);
        } catch (error) {
            this.flashMessages.warning(
                this.intl.t('fs.dashboard.banners.sys_admin.video_play_error_msg')
            );
        }
    }
}
