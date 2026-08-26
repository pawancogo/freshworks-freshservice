const OPTIONS = (intl) => {
	return [
		{
			name: intl.t(
				'fs.freddy_editor_copilot.writing_assistant.options.expand_text'
			),
			icon: 'shrink',
			urlPath: 'gen-ai/expand-text',
			errorLabel: 'expand_text',
			loadingText:
				'fs.freddy_editor_copilot.writing_assistant.options.expanding_text',
		},
		{
			name: intl.t(
				'fs.freddy_editor_copilot.writing_assistant.options.rephrase_text'
			),
			icon: 'table-style',
			urlPath: 'gen-ai/rephrase-text',
			errorLabel: 'rephrase_text',
			loadingText:
				'fs.freddy_editor_copilot.writing_assistant.options.rephrasing_text',
		},
		{
			groupName: intl.t(
				'fs.freddy_editor_copilot.writing_assistant.options.enhance_tone'
			),
			groupIcon: 'enhance-tone-vector',
			options: [
				{
					name: intl.t(
						'fs.freddy_editor_copilot.writing_assistant.options.professional'
					),
					urlPath: 'gen-ai/tone-enhancer',
					errorLabel: 'enhance_tone',
					tone: TONES.PROFESSIONAL,
					loadingText:
						'fs.freddy_editor_copilot.writing_assistant.options.enhancing_tone',
				},
				{
					name: intl.t(
						'fs.freddy_editor_copilot.writing_assistant.options.casual'
					),
					urlPath: 'gen-ai/tone-enhancer',
					errorLabel: 'enhance_text',
					tone: TONES.CASUAL,
					loadingText:
						'fs.freddy_editor_copilot.writing_assistant.options.enhancing_tone',
				},
				{
					name: intl.t(
						'fs.freddy_editor_copilot.writing_assistant.options.friendly'
					),
					urlPath: 'gen-ai/tone-enhancer',
					errorLabel: 'enhance_text',
					tone: TONES.FRIENDLY,
					loadingText:
						'fs.freddy_editor_copilot.writing_assistant.options.enhancing_tone',
				},
			],
		},
	];
};
const TONES = {
	PROFESSIONAL: 'professional',
	CASUAL: 'casual',
	FRIENDLY: 'friendly',
};

const MODEL_ATTRIBUTE_MAP = {
	article: 'article_id',
	ticket: 'ticket_id',
};

const MSG_END_POINT = 'gen-ai/rts-message';

export { OPTIONS, MSG_END_POINT, MODEL_ATTRIBUTE_MAP };
