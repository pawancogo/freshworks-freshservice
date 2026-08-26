import Modifier from 'ember-modifier';
import { next } from '@ember/runloop';

export default class AutoResize extends Modifier {

	resizeFn = this.resize.bind(this);

	constructor() {
		super(...arguments);
		next(() => this.element.addEventListener('input', this.resizeFn));
	}

	resize() {
		this.element.style.height = this.element.scrollHeight + 2 + 'px';
	}

	willRemove() {
		this.element.removeEventListener('input', this.resizeFn);
	}
}
