/*
	<RenderVueComponent @domElementSelector="html-id" @componentName="d42-component" @props={{hash hello="world"}}></RenderVueComponent>
*/

import Component from '@glimmer/component';

import { assert } from '@ember/debug';
import { action } from '@ember/object';
import { isPresent } from '@ember/utils';
import { inject as service } from '@ember/service';

import ENV from 'freshservice/config/environment';

const LIFECYCLE_EVENTS = {
	INIT: 'd42init',
	COMPONENT_MOUNTED: 'd42ComponentMounted',
	UNMOUNT: 'd42ComponentUnmounted',
};

export default class RenderVueComponentComponent extends Component {
	@service currentUser;

	constructor() {
		super(...arguments);
		window.IS_D42_MFE = true;
		this.validateParams();
	}

	validateParams() {
		assert('domElementSelector is required for render-vue-component', isPresent(this.args.domElementSelector));
		assert('componentName is required for render-vue-component', isPresent(this.args.componentName));
		assert('props is required for render-vue-component', isPresent(this.args.props));
	}

	get REMOTE_ENTRY_URL() {
		return ['development', 'test'].includes(ENV.environment) ? `${ENV.vueAssetUrl}/remoteEntry.js` : window.D42_URL;
	}

	get componentName() {
		return this.args.componentName;
	}

	get domElementSelector() {
		return `#${this.args.domElementSelector}`;
	}

	@action
	async dynamicImport(modulePath) {
		return await eval(`import('${modulePath}')`);
	}

	@action
	async loadRemoteEntry() {
		try {
			let { get, init } = await this.dynamicImport(this.REMOTE_ENTRY_URL);
			await init();
			const component = await get('./d42RemoteComponent');
			await component().default({
				componentName: this.componentName,
				domElementSelectorId: this.domElementSelector,
				props: this.args.props,
			});
			this.isComponentLoading = false;
			console.log(`[Vue] Successfully loaded component: ${this.componentName}`);
		} catch (error) {
			console.error(`[Vue] Error loading component: ${this.componentName}`, error);
		}
	}

	@action
	messageListener(e) {
		if (e.data.type === 'fs-vue-mfe-init' && e.data.domElementSelectorId === this.domElementSelector) {
			console.log('Message received from fs-vue-mfe-init', e.data);

			// expose port from MFE vue app
			this.messagePort = e.ports[0];
			// listedn to events and perform actions on lifecycle events
			this.messagePort.onmessage = (msgEvent) => {	
				const action = msgEvent?.data?.action;
				const lifecycleEvents = Object.values(LIFECYCLE_EVENTS);

				if (lifecycleEvents.includes(action)) {					
					this.args.eventLifecycleCallback?.(msgEvent.data, this.messagePort);
				} else {
					this.args.messageCallback?.(msgEvent.data);
				}
			};

			window.removeEventListener('message', this.messageListener);
		}
	}

	@action
	loadRenderComponent() {
		this.loadRemoteEntry();
		// the callback is responsible for listening to mount and unmount events from the vue app on the exposed message channel port
		const isInIframe = window !== window.parent;
  
		if (isInIframe) {
		  // Listen on parent window (contracts context) 
		  // If MFE component is rendered in iframe, listen to messages from the parent window (In contracts, association modal is opened as an Iframe within which D42 MFE component is loaded)
		  window.parent.addEventListener('message', this.messageListener);
		} else {
		  // Listen on current window (direct rendering context)
		  window.addEventListener('message', this.messageListener);
		}
	}

	@action
	destroyRenderComponent() {
		this.messagePort?.postMessage({ action: 'unmount' });
	}
}
