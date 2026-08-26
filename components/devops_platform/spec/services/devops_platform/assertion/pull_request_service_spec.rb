# frozen_string_literal: true

require_relative '../../../spec_helper'
require_relative 'pull_request_service_spec_helper'
RSpec.describe DevopsPlatform::Assertion::PullRequestService do
  include DevopsPlatform::Assertion::PullRequestServiceSpecHelper

  before_all do
    @change_instance = @account.itil_changes.first
  end

  describe 'pull request workflow data to devops microservice data' do

    it 'with sub condition' do
      allow_any_instance_of(DevopsPlatform::ProxyService).to receive(:perform).and_return(instance_double(RestClient::Response, body: { present: true }.to_json, code: 200))
      instance = DevopsPlatform::Assertion::PullRequestService.new(DevopsPlatform::Assertion::PullRequestServiceSpecHelper::WORKFLOW_SUBCONDITION_RAW_DATA, @change_instance)
      expect(instance.call).to be_present
      expect(instance.safe_send('body').to_json).to eq(get_pull_request_workflow_subcondition_data_refined_for_devops(@change_instance))
    end

    it 'test va handler for pull request' do
      va_handler_instance = Va::Handlers::PullRequest.new({}, {})
      allow_any_instance_of(DevopsPlatform::Assertion::PullRequestService).to receive(:call).and_return({Va::Constants::KEY_PRESENT => true})
      expect(va_handler_instance.matches(@change_instance)).to be_truthy
    end
  end
end
