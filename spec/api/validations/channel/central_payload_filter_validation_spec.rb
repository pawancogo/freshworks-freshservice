# frozen_string_literal: true
require_relative '../../../spec_helper'
RSpec.describe Channel::CentralPayloadFilterValidation do

  context 'when module is invalid' do
    it 'should give error' do
      controller_params = { id: '1', applied_action: 'disassociate', applied_entity: 'pull_request', data: [{ id: 141, url: 'https://azurecom/work-item/141' }, { id: 142, url: 'https://azurecom/work-item/142' }] }
      payload = Channel::CentralPayloadFilterValidation.new(controller_params, nil, false)
      expect(payload.valid?(:callback)).to(eq(false))
      expect(payload.errors.full_messages.include?('Module It should be of type String')).to eq(true)
      expect(payload.errors.details[:module][0]).to eq({ error: :datatype_mismatch, expected_data_type: String, code: :missing_field })

      controller_params = { module: 'incident', id: '1', applied_action: 'disassociate', applied_entity: 'pull_request', data: [{ id: 141, url: 'https://azurecom/work-item/141' }, { id: 142, url: 'https://azurecom/work-item/142' }] }
      payload = Channel::CentralPayloadFilterValidation.new(controller_params, nil, false)
      expect(payload.valid?(:callback)).to(eq(false))
      expect(payload.errors.full_messages.include?("Module It should be one of these values: 'change'")).to eq(true)
      expect(payload.errors.details[:module][0]).to eq({ error: :not_included, list: 'change' })
    end
  end

  context 'when id is invalid' do
    it 'should give error' do
      controller_params = { module: 'change', applied_action: 'disassociate', applied_entity: 'pull_request', data: [{ id: 141, url: 'https://azurecom/work-item/141' }, { id: 142, url: 'https://azurecom/work-item/142' }] }
      payload = Channel::CentralPayloadFilterValidation.new(controller_params, nil, false)
      expect(payload.valid?(:callback)).to(eq(false))
      expect(payload.errors.full_messages.include?('Id It should be of type String')).to eq(true)
      expect(payload.errors.details[:id][0]).to eq({ error: :datatype_mismatch, expected_data_type: String, code: :missing_field })

      controller_params = { module: 'change', id: 1, applied_action: 'disassociate', applied_entity: 'pull_request', data: [{ id: 141, url: 'https://azurecom/work-item/141' }, { id: 142, url: 'https://azurecom/work-item/142' }] }
      payload = Channel::CentralPayloadFilterValidation.new(controller_params, nil, false)
      expect(payload.valid?(:callback)).to(eq(false))
      expect(payload.errors.full_messages.include?('Id It should be of type String')).to eq(true)
      expect(payload.errors.details[:id][0]).to eq({ error: :datatype_mismatch, expected_data_type: String, prepend_msg: :input_received, given_data_type: Integer })
    end
  end

  context 'when applied_action is invalid' do
    it 'should give error' do
      controller_params = { module: 'change', id: '1', applied_entity: 'pull_request', data: [{ id: 141, url: 'https://azurecom/work-item/141' }, { id: 142, url: 'https://azurecom/work-item/142' }] }
      payload = Channel::CentralPayloadFilterValidation.new(controller_params, nil, false)
      expect(payload.valid?(:callback)).to(eq(false))
      expect(payload.errors.full_messages.include?('Applied action It should be of type String')).to eq(true)
      expect(payload.errors.details[:applied_action][0]).to eq({ error: :datatype_mismatch, expected_data_type: String, code: :missing_field })

      controller_params = { module: 'change', id: '1', applied_action: 'unlink', applied_entity: 'pull_request', data: [{ id: 141, url: 'https://azurecom/work-item/141' }, { id: 142, url: 'https://azurecom/work-item/142' }] }
      payload = Channel::CentralPayloadFilterValidation.new(controller_params, nil, false)
      expect(payload.valid?(:callback)).to(eq(false))
      expect(payload.errors.full_messages.include?("Applied action It should be one of these values: 'associate,disassociate'")).to eq(true)
      expect(payload.errors.details[:applied_action][0]).to eq({ error: :not_included, list: 'associate,disassociate' })
    end
  end

  context 'when applied_entity is invalid' do
    it 'should give error' do
      controller_params = { module: 'change', id: '1', applied_action: 'associate', data: [{ id: 141, url: 'https://azurecom/work-item/141' }, { id: 142, url: 'https://azurecom/work-item/142' }] }
      payload = Channel::CentralPayloadFilterValidation.new(controller_params, nil, false)
      expect(payload.valid?(:callback)).to(eq(false))
      expect(payload.errors.full_messages.include?('Applied entity It should be of type String')).to eq(true)
      expect(payload.errors.details[:applied_entity][0]).to eq({ error: :datatype_mismatch, expected_data_type: String, code: :missing_field })

      controller_params = { module: 'change', id: '1', applied_action: 'associate', applied_entity: 'repository', data: [{ id: 141, url: 'https://azurecom/work-item/141' }, { id: 142, url: 'https://azurecom/work-item/142' }] }
      payload = Channel::CentralPayloadFilterValidation.new(controller_params, nil, false)
      expect(payload.valid?(:callback)).to(eq(false))
      expect(payload.errors.full_messages.include?("Applied entity It should be one of these values: 'work_item,pull_request,pipeline_run'")).to eq(true)
      expect(payload.errors.details[:applied_entity][0]).to eq({ error: :not_included, list: 'work_item,pull_request,pipeline_run' })
    end
  end

  context 'when data is invalid' do
    it 'should give error' do
      controller_params = { module: 'change', id: '1', applied_action: 'associate', applied_entity: 'work_item', data: nil }
      payload = Channel::CentralPayloadFilterValidation.new(controller_params, nil, false)
      expect(payload.valid?(:callback)).to(eq(false))
      expect(payload.errors.full_messages.include?('Data It should be of type Array')).to eq(true)
      expect(payload.errors.details[:data][0]).to eq({ error: :datatype_mismatch, expected_data_type: Array, prepend_msg: :input_received, given_data_type: 'Null'})

      controller_params = { module: 'change', id: '1', applied_action: 'associate', applied_entity: 'work_item', data: [] }
      payload = Channel::CentralPayloadFilterValidation.new(controller_params, nil, false)
      expect(payload.valid?(:callback)).to(eq(false))
      expect(payload.errors.full_messages.include?('Data It should not be blank as this is a mandatory field')).to eq(true)
      expect(payload.errors.details[:data][0]).to eq({ error: :blank })

      controller_params = { module: 'change', id: '1', applied_action: 'associate', applied_entity: 'work_item', data: %w[a b] }
      payload = Channel::CentralPayloadFilterValidation.new(controller_params, nil, false)
      expect(payload.valid?(:callback)).to(eq(false))
      expect(payload.errors.full_messages.include?('Data It should be of type key/value pair')).to eq(true)
      expect(payload.errors.details[:data][0]).to eq({ error: :datatype_mismatch, expected_data_type: 'key/value pair', nested_field: '[0]'})

      controller_params = { module: 'change', id: '1', applied_action: 'associate', applied_entity: 'work_item', data: [{ url: 'https://azurecom/work-item/141' }, { id: 142, url: 'https://azurecom/work-item/142' }] }
      payload = Channel::CentralPayloadFilterValidation.new(controller_params, nil, false)
      expect(payload.valid?(:callback)).to(eq(false))
      expect(payload.errors.full_messages.include?('Data It should be of type Positive Integer')).to eq(true)
      expect(payload.errors.details[:data][0]).to eq({ error: :datatype_mismatch, expected_data_type: :'Positive Integer', code: :missing_field, nested_field: '[0].id'})

      controller_params = { module: 'change', id: '1', applied_action: 'associate', applied_entity: 'work_item', data: [{ id: '141', url: 'https://azurecom/work-item/141' }, { id: 142, url: 'https://azurecom/work-item/142' }] }
      payload = Channel::CentralPayloadFilterValidation.new(controller_params, nil, false)
      expect(payload.valid?(:callback)).to(eq(false))
      expect(payload.errors.full_messages.include?('Data It should be of type Positive Integer')).to eq(true)
      expect(payload.errors.details[:data][0]).to eq({ error: :datatype_mismatch, expected_data_type: :'Positive Integer', code: :datatype_mismatch, nested_field: '[0].id'})

      controller_params = { module: 'change', id: '1', applied_action: 'associate', applied_entity: 'work_item', data: [{ id: 141 }, { id: 142, url: 'https://azurecom/work-item/142' }] }
      payload = Channel::CentralPayloadFilterValidation.new(controller_params, nil, false)
      expect(payload.valid?(:callback)).to(eq(false))
      expect(payload.errors.full_messages.include?('Data It should be of type String')).to eq(true)
      expect(payload.errors.details[:data][0]).to eq({ error: :datatype_mismatch, expected_data_type: String, code: :missing_field, nested_field: '[0].url'})

      controller_params = { module: 'change', id: '1', applied_action: 'associate', applied_entity: 'work_item', data: [{ id: 141, url: 1234 }, { id: 142, url: 'https://azurecom/work-item/142' }] }
      payload = Channel::CentralPayloadFilterValidation.new(controller_params, nil, false)
      expect(payload.valid?(:callback)).to(eq(false))
      expect(payload.errors.full_messages.include?('Data It should be of type String')).to eq(true)
      expect(payload.errors.details[:data][0]).to eq({ error: :datatype_mismatch, expected_data_type: String, nested_field: '[0].url'})
    end
  end

  context 'when all fields are valid' do
    it 'should not give error' do
      controller_params = { module: 'change', id: '1', applied_action: 'disassociate', applied_entity: 'pull_request', data: [{ id: 141, url: 'https://azurecom/work-item/141' }, { id: 142, url: 'https://azurecom/work-item/142' }] }
      payload = Channel::CentralPayloadFilterValidation.new(controller_params, nil, false)
      expect(payload.valid?(:callback)).to eq(true)
    end
  end
end
