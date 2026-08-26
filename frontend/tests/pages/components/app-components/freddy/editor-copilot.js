import writingAssistant from 'freshservice/tests/pages/components/app-components/freddy/editor-copilot/writing-assistant';

export default {
	editorCopilot: {
		scope: '.freddy-editor-copilot',
		textareaField: {
			scope: 'textarea',
		},
	},
	editorCopilotFooter: {
		scope: '.freddy-editor-copilot-footer',
		freddyWritingAssistant: {
			...writingAssistant,
		},
		languageSelectionDropdown: {
			scope: '.language-selection-dropdown',
			languageSelectionTrigger: {
				scope: '.ember-power-select-trigger',
			},
			languageOption: {
				scope: '.language-option',
			},
		},
	},
};
