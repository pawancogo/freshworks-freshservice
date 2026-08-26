# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Change::ChangeEventBlueprint, type: :blueprint do
  include Change::ChangeWindowsTestHelper

  describe 'JSON render' do
    let(:change_event) { create_change_event }

    context 'private_api view' do
      it 'renders expected fields' do
        json = Change::ChangeEventBlueprint.render_as_json(change_event, view: :private_api)
        expected_keys = %w(additional_info criteria)
        expect(json.keys).to match_array(expected_keys)
      end
    end

    context 'private_api_cab_meeting view' do
      it 'renders expected fields' do
        json = Change::ChangeEventBlueprint.render_as_json(change_event, view: :private_api_cab_meeting)
        expected_keys = %w(additional_info criteria reminder_info)
        expect(json.keys).to match_array(expected_keys)
      end
    end

    context 'associated_skeleton view' do
      it 'renders only expected fields' do
        json = Change::ChangeEventBlueprint.render_as_json(change_event, view: :associated_skeleton)
        expected_keys = %w(id type additional_info reminder_info)
        expect(json.keys).to match_array(expected_keys)
      end
    end
  end
end
