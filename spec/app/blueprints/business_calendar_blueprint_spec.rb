# frozen_string_literal: true

require 'spec_helper'

RSpec.describe BusinessCalendarBlueprint, type: :blueprint do
  include BusinessCalendarsHelper

  let(:business_calendar) { create_business_calendar }

  describe 'config_dependencies view' do
    it 'renders config_dependencies view and covers line 38 transform_dependency call' do
      # Render the config_dependencies view which calls line 38
      json = described_class.render_as_json(business_calendar, view: :config_dependencies)

      # Assert response structure
      expect(json.keys).to match_array(['dependencies'])
      expect(json['dependencies']).to be_an(Array)

      # Test with business calendar that has condition data
      business_calendar_with_conditions = create_business_calendar({
        condition_data: { 'all' => [{ 'name' => 'priority', 'operator' => 'is', 'value' => '1' }] }.to_json
      })

      json_with_conditions = described_class.render_as_json(business_calendar_with_conditions, view: :config_dependencies)
      expect(json_with_conditions.keys).to match_array(['dependencies'])
      expect(json_with_conditions['dependencies']).to be_an(Array)

      # Test with business calendar without condition data
      business_calendar_without_conditions = create_business_calendar({ condition_data: nil })
      json_without_conditions = described_class.render_as_json(business_calendar_without_conditions, view: :config_dependencies)
      expect(json_without_conditions.keys).to match_array(['dependencies'])
      expect(json_without_conditions['dependencies']).to be_an(Array)
    end
  end

end
