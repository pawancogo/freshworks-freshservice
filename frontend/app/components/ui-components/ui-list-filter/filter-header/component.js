import Component from '@ember/component';

export default Component.extend({
	classNames: 'ui-list-filter',

	/**
	 * Method to check if modern page is enabled
	 * @returns {boolean} True if modern page is enabled, false otherwise
	 */
	get isModernPage() {
		return window.mode === 'modern-ui';
	}
});