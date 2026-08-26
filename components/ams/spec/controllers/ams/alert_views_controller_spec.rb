# frozen_string_literal: true

require_relative '../../spec_helper'

module Ams
  RSpec.describe AlertViewsController, type: :controller, v2_controller: true do
    routes { Ams::Engine.routes }
    before { setup }
    shared_examples 'alert_table_view_preference' do |input_val, expected_val|
      context "when input_val: #{input_val}" do
        it 'updates the user preference correctly' do
          put :update_preference, params: { view_preference: input_val }
          expect(response).to have_http_status(:no_content)
          expect(User.current.alert_ui_preference).to eql(expected_val)
        end
      end
    end

    include_examples 'alert_table_view_preference', 'compact', 'compact'
    include_examples 'alert_table_view_preference', 'table', 'table'
    include_examples 'alert_table_view_preference', 'invalid_value', 'table'
  end
end
