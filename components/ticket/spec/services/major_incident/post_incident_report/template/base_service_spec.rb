# frozen_string_literal: true

require_relative '../../../../spec_helper'

module MajorIncident
  module PostIncidentReport
    module Template
      RSpec.describe BaseService, type: :service do
        let(:params) do
          {
            title: Faker::Lorem.word,
            content_html: Faker::Lorem.sentence
          }
        end
        let(:template) { FactoryBot.create(:post_incident_report_template, account_id: @account.id, state: :active) }

        describe '#placeholder_hash' do
          it 'raises NotImplementedError' do
            parser = described_class.new(template, params)
            expect { parser.send(:build_template) }.to raise_error(NotImplementedError)
          end
        end
      end
    end
  end
end
