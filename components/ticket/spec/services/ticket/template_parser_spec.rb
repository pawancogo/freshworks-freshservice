# frozen_string_literal: true

require_relative '../../spec_helper'

module Ticket
  RSpec.describe TemplateParser, type: :service do
    include ::Ticket::TicketsTestHelper

    let(:ticket) { create_ticket }

    describe '#parse' do
      let(:content_html) { '<p>Subject {{ ticket.subject }}</p><script></script>' }

      it 'returns sanitized parsed HTML content' do
        parser = TemplateParser.new(ticket, content_html)
        parsed_content = parser.call

        expect(parsed_content).to eq("<p>Subject #{ticket.subject}</p>")
      end
    end

    describe '#parsed_template' do
      let(:content_html) { '<p>Subject {{ ticket.subject }}</p>' }

      it 'renders the Liquid template with placeholders' do
        parser = TemplateParser.new(ticket, content_html)
        parsed_template = parser.send(:parsed_template)

        expect(parsed_template).to eq("<p>Subject #{ticket.subject}</p>")
      end
    end
  end
end
