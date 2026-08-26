# frozen_string_literal: true

require_relative '../../../spec_helper'
require_relative 'work_item_service_spec_helper'
RSpec.describe DevopsPlatform::Assertion::WorkItemService do
  include DevopsPlatform::Assertion::WorkItemServiceSpecHelper

  before_all do
    @change_instance = @account.itil_changes.first
  end

  describe 'work item workflow data to devops microservice data' do

    it 'with sub condition' do
      allow_any_instance_of(DevopsPlatform::ProxyService).to receive(:perform).and_return(instance_double(RestClient::Response, body: { present: true }.to_json, code: 200))
      instance = DevopsPlatform::Assertion::WorkItemService.new(DevopsPlatform::Assertion::WorkItemServiceSpecHelper::WORKFLOW_SUBCONDITION_RAW_DATA, @change_instance)
      expect(instance.call).to be_present
      expect(instance.safe_send('body').to_json).to eq(get_work_item_workflow_subcondition_data_refined_for_devops(@change_instance))
    end

    it 'test va handler for work item' do
      va_handler_instance = Va::Handlers::WorkItem.new({}, {})
      allow_any_instance_of(DevopsPlatform::Assertion::WorkItemService).to receive(:call).and_return({Va::Constants::KEY_PRESENT => true})
      expect(va_handler_instance.matches(@change_instance)).to be_truthy
    end
  end
end
