import Component from '@glimmer/component';
import { tracked } from "@glimmer/tracking";
import EmberObject from '@ember/object';

export default class WorkspaceLogoComponent extends Component {
	@tracked showLetterLogo = true;
	@tracked logoLoaderClass = this.workspaceLogo ? 'ws-logo-loader' : '';

	get logoId() {
		return this.workspace.get('logo_id') || this.workspace.get('preferences')?.logo_id;
	}

	get canShowTextLogo() {
		return !this.logoIcon && (this.showLetterLogo || !this.workspaceLogo);
	}

	get logoIcon() {
		return this.workspace.get('logo_icon') || this.workspace.get('preferences')?.logo_icon;
	}

	get wsPrefix() {
		return this.workspace.get('name')?.substring(0, 2).toUpperCase();
	}

	get workspace() {
		const _workspace = this.args.workspace || {};
		// direct backend data through add-on will be a js Object; so converting to EmberObject (proxy)
		return _workspace && typeof _workspace.get === 'undefined' ? EmberObject.create(_workspace) : _workspace;
	}

	get workspaceLogo() {
		const _workspaceLogo = this.workspace.get('workspaceLogo') || this.workspace.get('workspace_logo');
		// during workspace logo update 'workspaceLogo' property will have object of image instead of url
		return typeof _workspaceLogo === 'object' ? '' : _workspaceLogo;
	}

	get logoTypeClass(){
		return this.canShowTextLogo ? `ws-logo ws-bg-${this.logoId}` : 'ws-image';
	}

	constructor() {
		super(...arguments);
		this.logoError = this._logoError.bind(this);
		this.logoLoad = this._logoLoad.bind(this);
	}

	_logoError() {
		this.showLetterLogo = true;
		this.logoLoaderClass = '';
	}

	_logoLoad() {
		this.showLetterLogo = false;
		this.logoLoaderClass = '';
	}
}
