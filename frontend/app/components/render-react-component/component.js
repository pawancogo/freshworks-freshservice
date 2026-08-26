import Component from '@glimmer/component';
import { action } from '@ember/object';
import ENV from 'freshservice/config/environment';
import { isPresent } from '@ember/utils';
import { assert } from '@ember/debug';
import ReactComponentAnalytics from 'freshservice/Class/react-component-analytics';
import { LIFECYCLE_EVENTS } from 'freshservice/constants/react/render-component-map';

export default class RenderReactComponentComponent extends Component {
	analytics = null;

	constructor() {
		super(...arguments);

		this.validateParams();
		this.analytics = new ReactComponentAnalytics(
			this.componentName,
			this.args.trackComponentRenderTime
		);
	}

	validateParams() {
		assert(
			'domElementSelectorId is required for render-react-component',
			isPresent(this.args.domElementSelectorId)
		);
		assert(
			'componentName is required for render-react-component',
			isPresent(this.args.componentName)
		);
		assert(
			'moduleName is required for render-react-component',
			isPresent(this.args.moduleName)
		);
		assert(
			'props is required for render-react-component',
			isPresent(this.args.props)
		);
	}

	get REMOTE_ENTRY_URL() {
		return ['development', 'test'].includes(ENV.environment) ? `${ENV.reactAssetUrl}/remoteEntry.js` : window.REACT_URL;
	}

	get componentName() {
		return this.args.componentName;
	}

	get domElementSelectorString() {
		return `#${this.args.domElementSelectorId}`;
	}

	// SET renderReactComponent's prop devMode TO 'true' IF U WANT TO LOAD COMPONENT IN DEV MODE
	get DEV_SERVER_MODE() {
		return this.args.devMode || false;
	}

	@action
	async dynamicImport(modulePath) {
		return await eval(`import('${modulePath}')`);
	}

	@action
	setupReactRefresh() {
		if (!window.__vite_plugin_react_preamble_installed__) {
			this.dynamicImport(`${ENV.reactAssetUrl}/@react-refresh`)
			.then(async (RefreshRuntime) => {
				RefreshRuntime.default.injectIntoGlobalHook(window);
				window.$RefreshReg$ = () => {};
				window.$RefreshSig$ = () => (type) => type;
				window.__vite_plugin_react_preamble_installed__ = true;
			})
			.catch((error) => {
				console.error('Failed to load React Refresh runtime', error);
			});
		}
	}

	@action
	async loadRemoteEntry(isDev) {
		try {
			let { get, init } = await this.dynamicImport(this.REMOTE_ENTRY_URL);
			await init();
			const component = await get('./renderComponent');
			await component().default({
				moduleName: this.args.moduleName,
				componentName: this.componentName,
				domElementSelectorId: this.domElementSelectorString,
				props: this.args.props,
			});
			this.isComponentLoading = false;
			console.log(
				`[React] Successfully loaded React ${this.componentName} in ${
					isDev ? 'Dev mode (5173)' : 'Prod mode'
				}`
			);
		} catch (error) {
			console.error(
				`[React] Error loading React ${this.componentName} in ${
					isDev ? 'Dev mode (5173)' : 'Prod mode'
				}`,
				error
			);
		}
	}

	@action
	loadReactRenderComponentBasedOnSetup() {
		this.analytics.initAnalyticsTracking();

		this.setupRenderComponent(this.DEV_SERVER_MODE);
		this.listenToReactMessage();
	}

	@action
	setupRenderComponent(isDev) {
		// 1. Setup HMR in dev mode
		if (isDev) {
			this.setupReactRefresh();
		}

		// 2. Load the remote entry
		this.loadRemoteEntry(isDev);
	}

	@action
	messageListener(e) {
		if (
			e.data.type === 'fs-react-mfe-host-main-init' &&
			e.data.domElementSelectorId === this.domElementSelectorString
		) {
			this.messagePort = e.ports[0];
			this.messagePort.onmessage = (msgEvent) => {
				const action = msgEvent?.data?.action;
				const lifecycleEvents = Object.values(LIFECYCLE_EVENTS);

				if (lifecycleEvents.includes(action)) {
					this.args.eventLifecycleCallback(msgEvent.data, this.messagePort);
				} else {
					this.args.messageCallback?.(msgEvent.data);
				}

				this.analytics.trackMetrics(action);
			};

			window.removeEventListener('message', this.messageListener);
		}
	}

	@action
	listenToReactMessage() {
		window.addEventListener('message', this.messageListener);
	}

	@action
	destroyMessageListener() {
		this.messagePort?.postMessage({ action: 'unmount' });
	}
}
