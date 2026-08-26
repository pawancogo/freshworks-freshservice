const RTS_DATA = {
	msg: '{"message_id":"985fa217"}',
};

/**
 * -> Overriding the subscribeFreddyChannel Method of Writing-assistant-freddy-rts service
 * Since it is an RTS service that is not registered with Mirage, we have overridden the service methods.
 * @param {*} service -> Writing-assistant-freddy-rts service instance
 */
const subscribeService = (service) => {
	service.subscribeFreddyChannel = async (generateRefinedText, onResponseFromRTS) => {
		await generateRefinedText();
		onResponseFromRTS(RTS_DATA);
	};
};

/**
 * -> Overriding the unSubscribeFreddyChannel Method of Writing-assistant-freddy-rts service
 * Since it is an RTS service that is not registered with Mirage, we have overridden the service methods.
 * @param {*} service -> Writing-assistant-freddy-rts service instance
 */
const unSubscribeService = (service) => {
	service.unSubscribeFreddyChannel = (generateRefineTextErrorCallback) => {
		generateRefineTextErrorCallback();
	};
};

export { subscribeService, unSubscribeService };
