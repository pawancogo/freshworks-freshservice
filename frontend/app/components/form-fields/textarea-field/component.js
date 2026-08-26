import textAreaFieldComponent from 'ember-form-for/components/form-fields/textarea-field';

import { isPresent } from '@ember/utils';
import { reads } from '@ember/object/computed';
import { next } from '@ember/runloop';
import { guidFor } from '@ember/object/internals';
import { get, set, computed, defineProperty } from '@ember/object';
import { parseRichTextToText } from 'freshservice/utils/common';

export default textAreaFieldComponent.extend({
	isMiniPara: reads('schema.isMiniPara'),
	maxChar: reads('schema.maxChar'),
	isRichText: reads('fieldOptions.richText'),
	freddyCopilotOptions: reads('fieldOptions.freddyCopilotOptions'),

	formScope: computed('object.hasErrors', function () {
		return {
			showErrorMessage: get(this, 'object.hasErrors')
		};
	}),
	errorId: computed(function() {
		return guidFor({});
	}),
	labelId: computed(function() {
		return guidFor({});
	}),
	hintPosition: computed(function() {
		return get(this, 'fieldOptions.hintPosition') || 'top';
	}),
	renderHintOnTop: computed(function() {
		// eslint-disable-next-line ember/no-get
		return (get(this, 'hintPosition') === 'top' || get(this, 'hintPosition') === 'topAndBottom');
	}),
	renderHintInBottom: computed(function() {
		// eslint-disable-next-line ember/no-get
		return (get(this, 'hintPosition') === 'bottom' || get(this, 'hintPosition') === 'topAndBottom');
	}),
	isCustomType: computed('fieldOptions', function () {
		let customType = get(this, 'fieldOptions.customType');
		if (customType === 'vendor-field' || customType === 'address-field') {
			return true;
		}
		else {
			return false;
		}
	}),
	control: computed('fieldOptions', {
		get() {
			let isRichText = isPresent(get(this, 'fieldOptions.richText'));
			let customType = get(this, 'fieldOptions.customType');
			if (customType === 'vendor-field') {
				return 'form-fields/vendor-field';
			}
			if (customType === 'address-field') {
				return 'form-fields/address-field';
			}
			if (customType === 'currency-field') {
				return 'form-fields/currency-field';
			}
			if (customType === 'warranty-field') {
				return 'form-fields/warranty-field';
			}
			return isRichText ? 'froala-editor-extended' : 'one-way-textarea';
		}
	}),
	// TODO: Have list of options with each option having condition and class to be added. Use the options to create the classes string

	formFieldClasses: computed('isMiniPara', 'fieldOptions.insertCannedResponse', 'hasEditorCopilot', 'hasWritingAssistant', function () {
		let formFieldClasses = 'textarea-field';
		if (this.get('isMiniPara')) {
			formFieldClasses += ' is-mini-para';
		}
		if (this.get('fieldOptions.insertCannedResponse')) {
			formFieldClasses += ' relative';
		}
		if (this.get('hasEditorCopilot')) {
			formFieldClasses += ' freddy-editor-copilot';
		}
		if(this.get('hasWritingAssistant')) {
			formFieldClasses += ' writing-assistant-wrapper';
		}
		return formFieldClasses;
	}),
	init() {
		this._super(...arguments);

		// defining property currentCharCount here as it depends on the dynamic value of `object.${this.propertyName}`
		defineProperty(this, 'currentCharCount', computed(`object.${this.propertyName}`, function() {
			let fieldValue = get(this.object, this.propertyName);

			return  fieldValue ? fieldValue.length : 0;
		}));
	},
	update(model, property, value) {
		set(model, property, value);
	},
	
	actions: {
		/**
		 * Triggers onFieldBlur callback when textarea value changes and loses focus
		 * Ex: Used by formula fields to trigger recalculation
		 */
		_handleChange() {
			const onFieldBlur = get(this, 'onFieldBlur');
			if (onFieldBlur) {
				const object = get(this, 'object');
				const propertyName = get(this, 'propertyName');
				const value = get(object, propertyName);
				onFieldBlur(object, propertyName, value, this);
			}
		}
	},

	/*
	description:
	InsertCannedResponseIntoEditor method serves the purpose of inserting a selected canned response into an editor.
	It takes in a `selectedCannedResponse` parameter, The selected canned response first checks if there's an existing content
	within the `object` and `propertyName` specified.
	If such content exists, it concatenates the selected canned response content with the existing content, separated by a space.
	If not, it directly assigns the selected canned response content
	*/
	onInsertCannedResponse(selectedCannedResponse) {
		const extractedContent = parseRichTextToText(selectedCannedResponse.data.contentHtml);
		const updatedContent = this.object?.[this.propertyName] ? this.object?.[this.propertyName] + ' ' + extractedContent : extractedContent;
		this.update(this.object, this.propertyName, updatedContent)
	},
	didInsertElement() {
		let textArea = document.getElementById(this.labelId);

		// the editor value set here is observed on did-update of EditorCopilot component
		// the did-update wont get triggered if the tracked prop modification is not done in next loop
		// Above is a behavior change in ember post 3.21 and hence "next" needs to be added - https://github.com/emberjs/ember.js/issues/19403
		if(this.fieldOptions?.freddyCopilotOptions?.length) {
			next(() => {
				if(!this.isDestroyed) {
					set(this, 'editor', textArea);
				}
			});
		}
	},
	/**
	 * This method sets `hasEditorCopilot` if editor copilot is added in the editor
	 * @param {boolean} hasEditorCopilot
	 */
	setHasEditorCopilot(hasEditorCopilot) {
		set(this, 'hasEditorCopilot', hasEditorCopilot);
	},
	/**
	 * This method sets `hasWritingAssistant` if writing assistant is added in the editor
	 * @param {boolean} hasWritingAssistant
	 */
	setHasWritingAssistant(hasWritingAssistant) {
		if(this.get('fieldOptions.addWritingAssistant')) {
			set(this, 'hasWritingAssistant', hasWritingAssistant);
		}
	}

});