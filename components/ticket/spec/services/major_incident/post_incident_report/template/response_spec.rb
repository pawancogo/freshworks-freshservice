# frozen_string_literal: true

require_relative '../../../../spec_helper'

module MajorIncident
  module PostIncidentReport
    module Template
      RSpec.describe Response do
        subject(:response) { described_class.new(success_status, response_object, error_options_present) }

        let(:success_status) { true }
        let(:response_object) { FactoryBot.create(:post_incident_report_template, account_id: @account.id, state: :active) }
        let(:error_options_present) { false }

        describe '#initialize' do
          it 'initializes with the correct attributes' do
            expect(response.success).to eq(success_status)
            expect(response.item).to eq(response_object)
            expect(response.error_options_present).to eq(error_options_present)
          end

          context 'when error_options_present is not provided' do
            subject(:response) { described_class.new(success_status, response_object) }

            it 'defaults error_options_present to false' do
              expect(response.error_options_present).to eq(false)
            end
          end
        end

        describe '#success?' do
          it 'returns the success status' do
            expect(response.success?).to eq(success_status)
          end
        end

        describe 'attributes' do
          it 'allows reading and writing for success' do
            response.success = false
            expect(response.success).to eq(false)
          end

          it 'allows reading and writing for item' do
            new_item = double('Helpdesk::PostIncidentReportTemplate', id: response_object.id)
            response.item = new_item
            expect(response.item).to eq(new_item)
          end

          it 'allows reading and writing for error_options_present' do
            response.error_options_present = true
            expect(response.error_options_present).to eq(true)
          end
        end
      end
    end
  end
end
