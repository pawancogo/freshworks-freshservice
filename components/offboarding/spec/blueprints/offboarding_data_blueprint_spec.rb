# frozen_string_literal: true

require_relative '../spec_helper'

RSpec.describe OffboardingDataBlueprint, type: :blueprint do
  include OffboardingHelper

  before do
    @account.reload
    @agent.make_current

    @offboarding_request = @account.offboarding_requests.create!(
      requester_id: @agent.id,
      status: Offboarding::Constants::STATUS[:draft],
      request_data: {}
    )

    @offboarding_data = Offboarding::OffboardingData.create!(
      requestable: @offboarding_request,
      actor_id: Offboarding::Constants::INITIATOR,
      field_data: sample_field_data,
      asset_data: sample_asset_data,
      software_data: sample_software_data
    )
  end

  describe 'support view' do
    let(:rendered_blueprint) do
      OffboardingDataBlueprint.render_as_json(@offboarding_data, view: :support)
    end

    it 'renders basic fields' do
      expected_keys = %w[actor_id created_at updated_at]
      expect(rendered_blueprint.keys).to include(*expected_keys)
    end

    it 'calls field_info with transform_entity_attachments: true' do
      expect(@offboarding_data).to receive(:field_info).with(transform_entity_attachments: true).and_call_original

      result = rendered_blueprint
      expect(result).to have_key('field_info')
    end

    it 'calls asset_data with transform_entity_attachments: true' do
      expect(@offboarding_data).to receive(:asset_data).with(transform_entity_attachments: true).and_call_original

      result = rendered_blueprint
      expect(result).to have_key('asset_data')
    end

    it 'calls software_data with transform_entity_attachments: true' do
      expect(@offboarding_data).to receive(:software_data).with(transform_entity_attachments: true).and_call_original

      result = rendered_blueprint
      expect(result).to have_key('software_data')
    end

    it 'renders all expected fields' do
      expected_keys = %w[actor_id created_at updated_at field_info asset_data software_data]
      expect(rendered_blueprint.keys).to match_array(expected_keys)
    end

    it 'transforms data correctly' do
      result = rendered_blueprint

      expect(result['field_info']).to be_present
      expect(result['asset_data']).to be_present
      expect(result['software_data']).to be_present
    end
  end

  private

  def sample_field_data
    [
      {
        'id' => 'field_1',
        'name' => 'test_field',
        'type' => 'text',
        'value' => 'test_value'
      }
    ]
  end

  def sample_asset_data
    {
      'common_fields' => [
        {
          'id' => 'asset_field_1',
          'name' => 'asset_test_field',
          'type' => 'text',
          'value' => 'asset_test_value'
        }
      ]
    }
  end

  def sample_software_data
    {
      'common_fields' => [
        {
          'id' => 'software_field_1',
          'name' => 'software_test_field',
          'type' => 'text',
          'value' => 'software_test_value'
        }
      ]
    }
  end
end
