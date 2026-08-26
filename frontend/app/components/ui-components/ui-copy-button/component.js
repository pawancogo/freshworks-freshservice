import Component from '@ember/component';
import { cancel, run } from '@ember/runloop';
import { computed, get, set, setProperties } from '@ember/object';

export default Component.extend({
	tagName        : '',
	type           : 'button',
	toggleCopyText : true,
	showText			 : false,
	toolTipPosition: 'auto',
	textPath   : 'fs.common.copy',
	onCopy: () => {},

	classes: computed('type,showText', function () {
		let showText = this.showText ? 'btn-icon-text': '';
		return this.type === 'button' ? `btn-icon ${showText}` : `btn-link btn-link-copy`;
	}),

	ariaLabel: computed('toggleCopyText', function () {
		return this.toggleCopyText ? this.intl.t(this.textPath) : this.intl.t('fs.common.copied');
	}),

	text: computed('toggleCopyText', function () {
		let text = this.intl.t(this.textPath);
		return this.toggleCopyText ? text : (this.type === 'link' ? this.intl.t('fs.common.copied'): text);
	}),

	willDestroyElement() {
		this._super(...arguments);
		cancel(get(this, 'runLater'));
	},

	actions: {
		clipboardCopySuccess() {
			const runLater = run.later(() => {
				set(this, 'toggleCopyText', true);
				this.onCopy();
			}, 1000);

			setProperties(this, {
				toggleCopyText: false,
				runLater,
			});
		}
	}
});
