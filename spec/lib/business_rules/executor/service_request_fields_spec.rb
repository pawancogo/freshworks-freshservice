# frozen_string_literal: true
require 'spec_helper'

RSpec.describe BusinessRules::Executor::ServiceRequestFields do
  let(:entity) { instance_double('BR Entity', requested_catalog_items: [double(id: 1, item_id: 101)]) }

  it 'populates hidden and non-editable fields for valid catalog items' do
    user_type = :agent
    runner = instance_double('ServiceRequestShowHide', hidden_item_fields: { '101' => ['field1'] }, non_editable_fields: ['field2'])

    allow(BusinessRules::Executor::ServiceRequestFields).to receive(:new).and_call_original
    allow(BusinessRules::Executor::ServiceRequest).to receive(:validate_show_hide).and_return(true)
    allow(BusinessRules::Executor::ServiceRequestShowHide).to receive(:new).and_return(runner)

    executor = BusinessRules::Executor::ServiceRequestFields.new(entity, user_type)
    executor.execute

    expect(executor.hidden_req_item_fields).to eq({ '1' => ['field1'] })
    expect(executor.non_editable_item_fields).to eq({ '1' => ['field2'] })
  end

  it 'does not populate fields when show/hide rules are not applicable' do
    user_type = :agent

    allow(BusinessRules::Executor::ServiceRequest).to receive(:validate_show_hide).and_return(false)

    executor = BusinessRules::Executor::ServiceRequestFields.new(entity, user_type)
    executor.execute

    expect(executor.hidden_req_item_fields).to be_empty
    expect(executor.non_editable_item_fields).to be_empty
  end

  it 'handles exceptions during rule execution and logs the error' do
    user_type = :agent

    allow(BusinessRules::Executor::ServiceRequestShowHide).to receive(:new).and_raise(StandardError, 'Unexpected error')
    allow(NewRelic::Agent).to receive(:notice_error)
    allow(Rails.logger).to receive(:error)

    executor = BusinessRules::Executor::ServiceRequestFields.new(entity, user_type)
    allow(executor).to receive(:run_show_hide_rules?).and_return(true)

    expect { executor.execute }.not_to raise_error
    expect(NewRelic::Agent).to have_received(:notice_error).with(instance_of(StandardError), hash_including(description: /Error while executing Business Rules/))
    expect(Rails.logger).to have_received(:error).with(/Error while executing Business Rules/)
  end
end
