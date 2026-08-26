# frozen_string_literal: true

require 'spec_helper'

RSpec.describe OnboardingDataBlueprint, type: :blueprint do
  before do
    @account.reload
    @agent.make_current

    @onboarding_request = @account.employee_onboardings.create!(
      requester_id: @agent.id,
      status: FormService::EmpOnboardingConstants::STATUS[:draft],
      request_data: []
    )

    @onboarding_data = OnboardingData.create!(
      requestable: @onboarding_request,
      actor_id: FormService::EmpOnboardingConstants::INITIATOR,
      field_data: sample_field_data,
      item_data: sample_item_data
    )
  end

  describe 'support view' do
    let(:rendered_blueprint) do
      OnboardingDataBlueprint.render_as_json(@onboarding_data, view: :support)
    end

    it 'renders basic fields' do
      expected_keys = %w[actor_id created_at updated_at item_data]
      expect(rendered_blueprint.keys).to include(*expected_keys)
    end

    it 'calls field_info with transform_entity_attachments: true' do
      expect(@onboarding_data).to receive(:field_info).with(transform_entity_attachments: true).and_call_original

      result = rendered_blueprint
      expect(result).to have_key('field_info')
    end

    it 'renders all expected fields' do
      expected_keys = %w[actor_id created_at updated_at item_data field_info]
      expect(rendered_blueprint.keys).to match_array(expected_keys)
    end

    it 'transforms data correctly' do
      result = rendered_blueprint

      expect(result['field_info']).to be_present
      expect(result['item_data']).to be_present
    end

    it 'includes actor_id from the data' do
      result = rendered_blueprint
      expect(result['actor_id']).to eq(FormService::EmpOnboardingConstants::INITIATOR)
    end

    it 'includes timestamps' do
      result = rendered_blueprint
      expect(result['created_at']).to be_present
      expect(result['updated_at']).to be_present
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

  def sample_item_data
    {
      'item_1' => [
        {
          'id' => 'item_field_1',
          'name' => 'item_test_field',
          'type' => 'text',
          'value' => 'item_test_value'
        }
      ]
    }
  end
end
