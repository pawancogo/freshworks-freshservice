import Component from '@glimmer/component';

import { A } from '@ember/array';
import { tracked } from '@glimmer/tracking';
import { computed, action } from '@ember/object';

// constants
const LANGUAGES = {
	'Html': 'html',
	'Css': 'css',
	'JavaScript': 'js',
	'Sass': 'sass ',
	'Xml': 'xml',
	'Ruby': 'ruby',
	'PHP': 'php',
	'Java': 'java',
	'C#': 'csharp',
	'C++': 'cpp',
	'Obj C': 'objc ',
	'Perl': 'perl',
	'Python': 'python',
	'VB': 'vbnet',
	'SQL': 'sql',
	'Generic Language': 'text'
};

export default class FormControlsContentEditorCodeInsert extends Component {
	targetElement = this.args.targetElement;

	languages = A(Object.keys(LANGUAGES));

	@tracked actionType = '';

	@computed('targetElement')
	get selectedLanguage() {
		return this.targetElement ? this.targetElement.getAttribute('data-code-brush') : this.languages.firstObject;
	}

	@computed('targetElement')
	get textAreaValue() {
		return this.targetElement ? this.targetElement.innerText
			.replace(/<br>/g, '\n')
			.replace(/&lt;/g, '<')
			.replace(/&gt;/g, '>')
			.replace(/&amp;/g, '&')
			.replace(new RegExp('&nbsp;', 'g'), '') : '';
	}

	@action
	onLanguageChange(selected) {
		this.selectedLanguage = selected;
	}

	@action
	onInputChange(description) {
		this.description = description.target.value;
	}

	@action
	removeCodeSnippet() {
		this.actionType = 'delete';
		this.updateToEditor();
	}

	@action
	updateToEditor() {
		this.args.insertCodeIntoEditor(
			this.description,
			this.targetElement,
			this.selectedLanguage,
			this.actionType,
			LANGUAGES[this.selectedLanguage]
		);
	}
}
