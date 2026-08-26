import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { APP_INFO_TABS } from 'freshservice/constants/ui-components/app-install-page';
export default class UiComponentsAppInstallPageComponent extends Component {
	@service intl;
	
	tabs = APP_INFO_TABS(this.app);

	get app(){
		return this.args.app;
	}

	get hasBadge(){
		return Boolean(this.app.badge);
	}

	get installLabel(){
		return this.args.installLabel || 'fs.common.install';
	}

	get hasScreenshots(){
		return this.app.screenshots?.length;
	}

	get inProgressMessage(){
		return this.app.inProgressMessage || this.intl.t('fs.app_install.inProgressMsg')
	}
}
