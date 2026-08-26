# frozen_string_literal: true

require 'spec_helper'

# Standalone spec for build_email_config_map - tests case-insensitive matching via compare_emails.
# Uses minimal setup (ticket double) to avoid heavy service-spec dependencies.
# Run: bundle exec rspec spec/lib/build_email_config_map_spec.rb
RSpec.describe 'Tickets::EmailTicketCallbackService#build_email_config_map', type: :unit do
  # Direct coverage of EmailParserUtil#compare_emails (lib/email_parser_util.rb line 19)
  describe 'EmailParserUtil#compare_emails' do
    subject { Object.new.extend(EmailParserUtil) }

    it 'returns true when emails match case-insensitively' do
      expect(subject.compare_emails('User@Example.com', 'user@example.com')).to be true
    end

    it 'returns false when emails do not match' do
      expect(subject.compare_emails('user@example.com', 'other@example.com')).to be false
    end

    it 'returns false when first email is nil' do
      expect(subject.compare_emails(nil, 'user@example.com')).to be false
    end

    it 'returns false when second email is nil' do
      expect(subject.compare_emails('user@example.com', nil)).to be false
    end

    it 'returns false when both emails are nil' do
      expect(subject.compare_emails(nil, nil)).to be false
    end

    it 'returns false when second arg is not a string (casecmp? returns nil)' do
      expect(subject.compare_emails('user@example.com', 123)).to be false
    end
  end

  let(:ticket) { double(workspace_id: 1) }
  let(:service) { Tickets::EmailTicketCallbackService.new(ticket, :create) }

  describe 'case-insensitive email matching via compare_emails' do
    it 'matches when to_email has different case' do
      email_config = double(to_email: 'IT-Support@company.com', reply_email: 'IT-Support@company.com')
      all_emails = ['it-support@company.com']
      ticket_email_configs = [email_config]

      result = service.send(:build_email_config_map, all_emails, ticket_email_configs)

      expect(result).to have_key('it-support@company.com')
      expect(result['it-support@company.com']).to eq(email_config)
    end

    it 'matches when reply_email has different case' do
      email_config = double(to_email: 'contact@example.com', reply_email: 'HelpDesk@acme.com')
      all_emails = ['helpdesk@acme.com']
      ticket_email_configs = [email_config]

      result = service.send(:build_email_config_map, all_emails, ticket_email_configs)

      expect(result).to have_key('helpdesk@acme.com')
      expect(result['helpdesk@acme.com']).to eq(email_config)
    end

    it 'matches both to_email and reply_email when cases differ' do
      email_config = double(to_email: 'HELPDESK@DEMO.COM', reply_email: 'CONTACT@DEMO.COM')
      all_emails = ['helpdesk@demo.com', 'contact@demo.com']
      ticket_email_configs = [email_config]

      result = service.send(:build_email_config_map, all_emails, ticket_email_configs)

      aggregate_failures do
        expect(result).to have_key('helpdesk@demo.com')
        expect(result).to have_key('contact@demo.com')
        expect(result['helpdesk@demo.com']).to eq(email_config)
        expect(result['contact@demo.com']).to eq(email_config)
      end
    end

    it 'matches multiple configs with different cases' do
      email_config1 = double(to_email: 'SalesTeam@test.com', reply_email: 'SalesTeam@test.com')
      email_config2 = double(to_email: 'marketing@test.com', reply_email: 'MARKETING@test.com')
      all_emails = ['salesteam@test.com', 'MARKETING@test.com', 'marketing@test.com']
      ticket_email_configs = [email_config1, email_config2]

      result = service.send(:build_email_config_map, all_emails, ticket_email_configs)

      aggregate_failures do
        expect(result).to have_key('salesteam@test.com')
        expect(result).to have_key('MARKETING@test.com')
        expect(result).to have_key('marketing@test.com')
        expect(result['salesteam@test.com']).to eq(email_config1)
        expect(result['MARKETING@test.com']).to eq(email_config2)
        expect(result['marketing@test.com']).to eq(email_config2)
      end
    end

    it 'returns empty when no config matches' do
      email_config = double(to_email: 'other@example.com', reply_email: 'other@example.com')
      all_emails = ['nomatch@example.com']
      ticket_email_configs = [email_config]

      result = service.send(:build_email_config_map, all_emails, ticket_email_configs)

      expect(result).to be_empty
    end
  end
end
