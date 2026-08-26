# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ErrorAlerts::WorkatoErrorParser do
  let(:mail_content) { File.read(Rails.root.join('spec/fixtures/files/workato_error_alerts_mail_content.txt')) }
  let(:parser) { described_class.new(mail_content) }

  describe '#parse' do
    it 'extracts all required fields from the mail content' do
      result = parser.parse

      expect(result).to eq({
        account_id: '12345',
        recipe_id: '789',
        recipe_name: 'Test Recipe Name',
        error_message: 'Connection failed: Network timeout',
        job_id: 'ABC123XYZ',
        folder_name: 'test_folder'
      })
    end

    it 'handles missing fields gracefully' do
      incomplete_content = <<-HTML
        <div>
          <h4>Error summary</h4>
          <p>Connection failed: Network timeout</p>
        </div>
      HTML

      parser = described_class.new(incomplete_content)
      result = parser.parse

      expect(result).to eq({
        account_id: nil,
        recipe_id: nil,
        recipe_name: nil,
        error_message: 'Connection failed: Network timeout',
        job_id: nil,
        folder_name: nil
      })
    end

    it 'strips whitespace from extracted values' do
      content_with_whitespace = <<-HTML
        <div>
          <h4>Error summary</h4>
          <p>  Connection failed: Network timeout  </p>
        </div>
      HTML

      parser = described_class.new(content_with_whitespace)
      result = parser.parse
      expect(result[:error_message]).to eq('Connection failed: Network timeout')
    end
  end
end
