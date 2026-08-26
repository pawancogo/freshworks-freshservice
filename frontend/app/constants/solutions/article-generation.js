const RTS_SOURCE = "fs_solution_article";
const RTS_INITIAL_PARAMS = [
	[{ channelName: '*' }],
	{ autoSubscribeAfterInit: false }
]

const FREDDY_GENERATED_SOURCE = 'generative_ai';

const ENTER_KEY_EVENT_OBJECT = {
	key: 'Enter',
	keyCode: 13,
	which: 13,
	bubbles: true
}

const MIN_PROMPT_LENGTH = 3;

const GENERATE_END_POINT = 'solutions/articles/generate';
const RTS_MSG_END_POINT = 'gen-ai/rts-message';

const MAX_RETRY_SUBSCRIPTION = 3;

export {RTS_SOURCE, RTS_INITIAL_PARAMS, FREDDY_GENERATED_SOURCE, RTS_MSG_END_POINT,
	ENTER_KEY_EVENT_OBJECT, MIN_PROMPT_LENGTH, GENERATE_END_POINT, MAX_RETRY_SUBSCRIPTION};
