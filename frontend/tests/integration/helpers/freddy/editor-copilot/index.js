import Response from 'ember-cli-mirage/response';

const MOCK_EXPANDED_TEXT_MESSAGE_RESPONSE = {
	message:
		'{"generated_text":"\\"Test Data\\" refers to a set of information that is used to evaluate the performance or functionality of a system or application. This data is typically created specifically for testing purposes and may not necessarily reflect real-world scenarios. Test data can include various types of information such as user profiles, input values, and expected outputs. It is important to use accurate and relevant test data to ensure that the system or application being tested is functioning properly and meets the desired requirements. Proper testing with appropriate test data can help identify and resolve any issues or bugs before the system or application is released to the public."}',
};
const MOCK_PARSE_TEXT_ERROR_RESPONSE = {
	message:
		'{"generated_text":"\\"Test Data" refers to a set of information that is used to evaluate the performance or functionality of a system or application"}',
};
const MOCK_NO_GENERATED_TEXT_RESPONSE = {
	message:
		'{"generate_text":"\\"Test Data\\" refers to a set of information that is used to evaluate the performance or functionality of a system or application. This data is typically created specifically for testing purposes and may not necessarily reflect real-world scenarios. Test data can include various types of information such as user profiles, input values, and expected outputs. It is important to use accurate and relevant test data to ensure that the system or application being tested is functioning properly and meets the desired requirements. Proper testing with appropriate test data can help identify and resolve any issues or bugs before the system or application is released to the public."}',
};
const MOCK_CONTENT_POLICY_VIOLATION_RESPONSE = {
	message:
		'{"error":{"code":"responsible_ai_policy_violation","message":"unable to perform"}}'
};

function addRtsMessageEndpoint() {
	this.server.get(`/api/_/gen-ai/rts-message`, () => {
		if (this.server.emptyGeneratedResponse) {
			return new Response({});
		}
		if (this.server.parseTextError) {
			return MOCK_PARSE_TEXT_ERROR_RESPONSE;
		}
		if (this.server.noGeneratedText) {
			return MOCK_NO_GENERATED_TEXT_RESPONSE;
		}
		if(this.server.policyViolationError) {
			return MOCK_CONTENT_POLICY_VIOLATION_RESPONSE;
		}
		if(this.server.invalidResopnse) {
			return { message: "{" };
		}
		if(this.server.emptyResponse) {
			return null;
		}

		return MOCK_EXPANDED_TEXT_MESSAGE_RESPONSE;
	});
}

export { addRtsMessageEndpoint, MOCK_EXPANDED_TEXT_MESSAGE_RESPONSE };
