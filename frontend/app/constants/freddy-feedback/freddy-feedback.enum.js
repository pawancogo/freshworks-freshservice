export const FeedbackButtonStates = Object.freeze({
	DEFAULT: 'DEFAULT',
	UPVOTED: 'UPVOTED',
	DOWNVOTED: 'DOWNVOTED'
});

export const FeedbackSentiments = Object.freeze({
	POSITIVE: 'positive',
	NEGATIVE: 'negative'
});

export const FeedbackFeatureType = Object.freeze({
	STS: 0,
	SKILL_FEEDBACK: 1,
	AUTO_TRANSLATE: 2,
	REPLY_GENERATOR: "reply_generator_feedback",
	WRITING_ASSISTANT: "writing_assistant_feedback",
	SUMMARY_GENERATOR: "ticket_summary_generator_feedback",
	RESOLUTION_GENERATOR: "resolution_notes_generator_feedback"
});

export const TEXT_FEEDBACK_ENDPOINT = '/api/_/freddy-feedback';

export const FeedbackEndpoint = '/api/_/feedback';
