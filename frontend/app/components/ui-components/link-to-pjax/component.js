import Component from '@glimmer/component';
import { isArray } from '@ember/array';
import { isPresent } from '@ember/utils';
import { jsonStringify } from 'freshservice/utils/common';

export default class UiComponentsLinkToPjaxComponent extends Component {
	ellipsis = isPresent(this.args.ellipsis) ? this.args.ellipsis : true;

	get hasModels() {
		if(isArray(this.args.transitionTo.models)) return true;
		return false;
	}

	get queryHash() {
		if(typeof this.args.transitionTo.queryParams === 'undefined') throw 'queryParams must be passed';

		let queryHash = {};
		let params = this.args.transitionTo.queryParams;
		params.forEach(param => {
			// to remove query params from getting applied to the link-to
			// https://github.com/emberjs/ember.js/issues/5274
			queryHash[param] = undefined;
		});

		return queryHash;
	}

	get transitionTo() {
		if(typeof this.args.transitionTo !== 'object') throw 'Object must be passed';
		let args = this.args.transitionTo;
		let allowedProps = ['name', 'model', 'models'];

		let baseTransition = {};
		allowedProps.forEach((prop) => {
			if(allowedProps.includes(prop) && isPresent(args[prop])) {
				baseTransition[prop] = args[prop];
			}
		});

		if(args?.options) {
			baseTransition.options = args.options;
		}

		return jsonStringify(baseTransition);
	}
}
