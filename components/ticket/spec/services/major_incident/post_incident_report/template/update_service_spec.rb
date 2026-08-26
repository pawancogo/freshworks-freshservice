# frozen_string_literal: true

require_relative '../../../../spec_helper'

module MajorIncident
  module PostIncidentReport
    module Template
      RSpec.describe UpdateService do
        let(:template) { FactoryBot.create(:post_incident_report_template, account_id: Account.current.id, state: 1) }
        let(:params) do
          {
            name: Faker::Lorem.word,
            template_data: Faker::Lorem.sentence,
            state: 1,
            primary: 1
          }
        end

        subject { described_class.new(template, params) }

        describe '#call' do
          context 'when the update is successful' do
            it 'updates the item attributes' do
              subject.call
              expect(template.name).to eq(params[:name])
              expect(template.template_data).to eq(params[:template_data])
              expect(template.state_before_type_cast).to eq(params[:state])
              expect(template.primary).to eq(params[:primary])
            end

            it 'returns a Response object with success status' do
              response = subject.call
              expect(response.success?).to be true
              expect(response.error_options_present).to be false
            end
          end

          context 'when the update fails due to invalid params' do
            before do
              params[:name] = nil # Force failure by invalidating title
              allow(template).to receive(:save).and_return(false)
            end

            it 'returns a Response object with failure status' do
              response = subject.call
              expect(response.success?).to be false
              expect(response.error_options_present).to be true
            end
          end
        end
      end
    end
  end
end
