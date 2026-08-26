# frozen_string_literal: true

require_relative '../../../spec_helper'

module Ticket
  module PostIncidentReport
    RSpec.describe BaseService, type: :service do
      let(:item) { double }
      let(:params) { { content_html: '<p>Hello</p>' } }

      describe '#placeholder_hash' do
        it 'raises NotImplementedError' do
          parser = described_class.new(item, params)
          expect { parser.send(:build_post_incident_report) }.to raise_error(NotImplementedError)
        end
      end
    end
  end
end
