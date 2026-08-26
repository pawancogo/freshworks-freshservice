/* eslint-disable no-console */

import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { action, computed } from '@ember/object';
import { singularize } from 'ember-inflector';
import localMoment from 'moment';

import { LANGUAGES } from 'freshservice/constants/common/languages';
import TimeUtil from 'freshservice/utils/time-util';
import routeProgress from 'freshservice/utils/route-nprogress';
import { hideAppLoading } from 'freshservice/utils/app-init';

import moduleToStylePath from 'freshservice/constants/module-to-style-path';

import ENV from '../config/environment';
const RTL_LOCALES = ['ar', 'he'];
const vendorRtlCssURL = '/a/assets/vendor.rtl.css';
const freshserviceRtlCssURL = '/a/assets/freshservice.rtl.css';
const ALL_CLOUD_TYPES = ['esm'];

export default class ApplicationRoute extends Route {
	@service moment;
	@service currentUser;
	@service currentAccount;
	@service router;
	@service migrate;

	constructor() {
		super(...arguments);

		this.router.on('routeDidChange', () => {
			if (window.userpilot) {
				console.log("userpilot reloaded from ember application route");
				window.userpilot.reload();
			}
		});
	}

	@computed
	get templateName() {
		let app = (ENV.APP.renderInEmber) ? 'application-dev' : 'application';

		return app;
	}

	async beforeModel(transition) {
		let userTimezone = TimeUtil.getMappedTimeZone(this.currentUser.timeZone);
		let currentLocale = this.currentUser.language || this.currentAccount.language || 'en';
		let currentUrl = this.router.location.getURL();

		if(currentUrl.includes('/preview?preview=true')) {
			let langParam =  currentUrl.split('lang=')[1];
			if(LANGUAGES.some(lang => lang.code === langParam)){
				currentLocale = langParam;
			}
		}
		if (localMoment.tz.zone(userTimezone)) {
			this.moment.setTimeZone(userTimezone);
		}

		this.moment.setLocale(TimeUtil.getMappedTimeLocales(currentLocale));

		this._loadCss(currentLocale);
		this._loadModuleCss(currentLocale, transition);
		await this.loadInitResources(currentLocale);
		await this.migrate.migrate();
	}

	async loadInitResources(currentLocale) {
		return this._loadTranslations(currentLocale);
	}

	async _loadTranslations(currentLocale) {
        let overrides = [], cloudOverrides = [];

        if ( currentLocale !== 'en' ) {
            overrides.push(await this.intl.loadTranslations('en'));
        }
        overrides.push(await this.intl.loadTranslations(currentLocale));

        overrides.forEach((override) => {
            override = override[this.currentAccount.mode];
            if (override) {
                if(this.currentAccount.cloudType?.name) {
                    cloudOverrides.push(override[this.currentAccount.cloudType?.name.toLowerCase()]);
                }
                //delete all cloudType objects from override
                ALL_CLOUD_TYPES.forEach((cloudType) => {
                    delete override[cloudType];
                })
            }
        });
		overrides.forEach((override) => {
			if (override) this.intl.addTranslations(currentLocale, override[this.currentAccount.mode]);
		});
		cloudOverrides.forEach((override) => {
			if (override) this.intl.addTranslations(currentLocale, override);
		});
    }

	setupController() {
		hideAppLoading();
	}

	_loadCss(currentLocale) {
		let [rootEl] = document.querySelectorAll(ENV.APP.rootElement);
		rootEl.setAttribute('lang', currentLocale);
		let _direction = RTL_LOCALES.indexOf(currentLocale) > -1 ? 'rtl' : 'ltr';
		rootEl.setAttribute('dir', _direction);
		if (_direction === 'rtl') {
			this.currentUser.set('isRtl', true);
			//remove ltr css in case of rtl languages
			let _css = document.querySelectorAll(`link[class='ltr']`);
			// converting nodeList into array below as forEach not supported for nodeList in IE.
			Array.prototype.slice.call(_css).forEach((n) => n.remove());

			this._injectCss(vendorRtlCssURL, _direction);
			this._injectCss(freshserviceRtlCssURL, _direction);
		} else {
			this.currentUser.set('isRtl', false);
		}
	}

	_loadModuleCss(currentLocale, transition) {
		if (ENV.OPTIONS.tests) return;

		let directionToConsider = RTL_LOCALES.indexOf(currentLocale) > -1 ? 'rtl' : 'ltr',
			directionToDiscard = RTL_LOCALES.indexOf(currentLocale) > -1 ? 'ltr' : 'rtl',
			targetNamePrefix = transition?.targetName?.split('.')[0], // ex: changes.show.print
			// If the route is print, use print module css instead of its parent module
			moduleName = transition?.targetName?.includes('print') ?
				`${singularize(targetNamePrefix)}-print` : // ex: change-print
				targetNamePrefix, // ex: changes
			stylePath = moduleToStylePath[directionToConsider][moduleName],
			moduleId = `${moduleName}-${directionToConsider}`,
			className = `${moduleId} module-${directionToConsider}`,
			styleToRemove = document.querySelectorAll(`link.module-${directionToDiscard}`);

		// No style config is available for the index route
		if(stylePath === undefined) {
			return;
		}

		Array.prototype.slice.call(styleToRemove).forEach((n) => n.remove());

		// load css file if not already present
		if(!document.querySelector(`link.${moduleId}`)) {
			this._injectCss(stylePath, className, moduleId);
		}

		this._tryCssPrefetch(moduleName, directionToConsider);
	}

	_injectCss(href, className, testId, prefetch = false) {
		let link = document.createElement('link');

		if (prefetch) {
			link.setAttribute('rel', 'prefetch');
			link.setAttribute('as', 'style');
			link.setAttribute('href', href);
		} else {
			link.setAttribute('rel', 'stylesheet');
			link.setAttribute('class', className);
			link.setAttribute('data-test-id', testId);
			link.setAttribute('href', href);
		}

		document.querySelectorAll('head')[0].appendChild(link);
	}

	/* Add <link rel=prefetch> based on the module-dependency config */
	_tryCssPrefetch(moduleName, directionToConsider) {

		/*
			CSS_PREFETCH_MODULES_MAP:
				Contains flow-dependent prefetch-hint modules, where `key` is the landing module
				and `value` is the next immediate reachable module
		*/
		// Ex: Tickets module css can be prefetched in Dashboard,
		// since Dashboard -> Tickets is the obvious navigation possible and this helps to load the latter faster.
		const CSS_PREFETCH_MODULES_MAP = {
			'dashboard': 'tickets'

			// Dependent module kv-pair goes here
		};

		const targetModuleName = CSS_PREFETCH_MODULES_MAP[moduleName];
		if (targetModuleName) {
			let targetStylePath = moduleToStylePath[directionToConsider][targetModuleName];
			let targetModuleId = `${targetModuleName}-${directionToConsider}`;
			let targetClassName = `${targetModuleId} module-${directionToConsider}`;

			// load css file if not already present
			if (!document.querySelector(`link.${targetModuleId}`)) {
				this._injectCss(targetStylePath, targetClassName, targetModuleId, true);
			}
		}
	}

	_startViewTransition(callback) {
		/* istanbul ignore if  */
		if (!document.startViewTransition) { // Fallback for browsers that don't support View Transitions (Non-chromium based browsers)
			callback();
			return;
		}

		document.startViewTransition(callback);
	}

	@action
	willTransition(transition) {
		const process = () => {
			// when popstate.pjax trigger, comparing current & next url to check if page need refresh or just transition,
			// so saving current url, in case of ember transition
			window.pjaxCurrentUrl = window.location.pathname;

			routeProgress.start();

			let currentLocale = this.currentUser.language || this.currentAccount.language || 'en';
			this._loadModuleCss(currentLocale, transition);
		};

		// Starts a view transition, if the browser supports it.
		// This is used to provide a smoother & consistent transition between ember navigation.
		// This is handled for legacy pages via css
		this._startViewTransition(process);
	}

	@action
	didTransition() {
		routeProgress.done();
		window.scrollTo(0, 0); //Scroll to top, to remove retained scrolled position
	}

	@action
	error() {
		routeProgress.done();
		return true;
	}

	@action
	stopBubble() {
		return false;
	}

}
