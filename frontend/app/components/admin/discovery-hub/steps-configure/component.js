import Component from '@glimmer/component';
import { action } from '@ember/object';
import { STEPS_CONFIGURE, D42_APP_CONFIG } from 'freshservice/constants/admin/discovery-hub';
import { tracked } from '@glimmer/tracking';
import translatePaths from 'freshservice/utils/translate-path-value';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { isObjectEmpty } from 'freshservice/utils/common';

export default class AdminDiscoveryHubStepsConfigure extends Component {
    @tracked currentStep = this.args.currentStep;
    @tracked stepData;
    @tracked completedStep = {};
    @tracked d42TemplateData = {};
    @service flashMessages;
    @service intl;
    @service fetch;
    d42Config = D42_APP_CONFIG;

    constructor() {
        super(...arguments);
        translatePaths(STEPS_CONFIGURE, this.intl);
        this.updateCurrentStep();
        if(this.currentStep > 0)
            Array.from({ length: this.currentStep }, (_, i) => i).map(i => this.completedStep[i] = true);
    }

    get isDownloadBtnDisabled() {
        return this.onDownload.isRunning || (this.stepData.id === 'd42_lic' ? false : !this.stepData.currentPlatform);
    }

    get stepsList() {
        return STEPS_CONFIGURE;
    }

    updateCurrentStep() {
        this.stepData = {
            ...STEPS_CONFIGURE[this.currentStep],
        };
    }

	@action
	beforeGalleryLoad() {
		this.args?.toggleMkpApp({ name: D42_APP_CONFIG.name, id: D42_APP_CONFIG.MKP_APP_ID[window.APP_ENV] }, this.onD42AppInstall);
	}
    
    @action
    onD42AppInstall() {
        window.location.reload(true);
        this.args.closeModal();
	}

    @action
    onUpdatePlatForm(obj) {
        this.stepData = {
            ...this.stepData,
            currentPlatform: obj
        };
    }

    @action
    goBack() {
        if(this.currentStep < 1) return;
        this.currentStep -= 1;
        this.updateCurrentStep();
    }

    @action
    goNext() {
        if(this.currentStep > 2) return;
        this.completedStep = { ...this.completedStep, [this.currentStep]: true };
        this.currentStep += 1;
        this.updateCurrentStep();
    }

    @action
    goToStep(step) {
        if(!this.completedStep[step]) return;
        this.currentStep = step;
        this.updateCurrentStep();
    }

    @(task(function*() {
        if(isObjectEmpty(this.d42TemplateData)) {
            yield this.fetch.request('cmdb/device42/proxy/download').then(data => this.d42TemplateData = data)
            .catch(() => this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong')));
        }
        // d42_lic is defined in constant discovery-hub.js
        if(this.stepData.id === 'd42_lic') {
            if(this.d42TemplateData.lic_key) document.getElementById('download-lic-key').click();
            else this.flashMessages.danger(this.intl.t('fs.discovery_hub.steps_configure.unable_to_download'));
            return;
        }
        if(!this.d42TemplateData[this.stepData.currentPlatform.id]) {
            this.flashMessages.danger(this.intl.t('fs.discovery_hub.steps_configure.unable_to_download'));
            return;
        }
        // trigger download in new tab
        window.open(this.d42TemplateData[this.stepData.currentPlatform.id], '_blank');
    })) onDownload;
}
