# frozen_string_literal: true

require_relative '../../../../spec_helper'

module MajorIncident
  module PostIncidentReport
    module Template
      RSpec.describe CreateService do
        let(:params) do
          {
            name: Faker::Lorem.word,
            template_data: Faker::Lorem.sentence,
            state: 1,
            is_related_incident_enabled: true
          }
        end

        subject { described_class.new(params) }

        describe '#initialize' do
          it 'initializes with the given params' do
            expect(subject.instance_variable_get(:@params)).to eq(params)
          end
        end

        describe '#call' do
          context 'when the template is successfully saved' do
            it 'builds a successful response' do
              response = subject.call
              expect(response.item.name).to eq(params[:name])
              expect(response.item.template_data).to eq(params[:template_data])
              expect(response.item.state_before_type_cast).to eq(params[:state])
              expect(response.item.is_related_incident_enabled).to eq(1)
            end

            it 'returns a Response object with success status' do
              response = subject.call
              expect(response.success?).to be true
              expect(response.error_options_present).to be false
            end
          end

          context 'when the template fails to save' do
            before do
              params[:name] = nil # Force failure by invalidating title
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
