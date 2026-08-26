# frozen_string_literal: true

require 'spec_helper'

class EmailHelperTest
  include Va::EmailHelperMethods

  def external_attr
    {}
  end

  def parse_email_text(email)
    { email: email }
  end
end

describe Va::EmailHelperMethods, type: :unit do
  include TicketHelper

  let(:test_object) { EmailHelperTest.new }
  let(:ticket) { create_ticket }

  describe '#update_cc_emails (private method testing)' do
    context 'when er_wf_sep_observability feature flag is enabled' do
      before do
        allow(Account.current).to receive(:er_wf_sep_observability?)
          .and_return(true)
      end

      context 'when cc_email has nil values for keys' do
      it 'should handle nil cc_emails gracefully' do
        # Setup ticket with partial cc_email hash (missing cc_emails key)
        ticket.cc_email = { reply_cc: ['existing@example.com'] }
        cc_email_values = ['new1@example.com', 'new2@example.com']

        result = test_object.send(:update_cc_emails, ticket, cc_email_values)

        expect(result).to eq(['new1@example.com', 'new2@example.com'])
        expect(ticket.cc_email[:cc_emails]).to eq(['new1@example.com', 'new2@example.com'])
        expect(ticket.cc_email[:reply_cc]).to eq(['existing@example.com', 'new1@example.com', 'new2@example.com'])
      end

      it 'should handle nil reply_cc gracefully' do
        # Setup ticket with partial cc_email hash (missing reply_cc key)
        ticket.cc_email = { cc_emails: ['existing@example.com'] }
        cc_email_values = ['new1@example.com', 'new2@example.com']

        result = test_object.send(:update_cc_emails, ticket, cc_email_values)

        expect(result).to eq(['new1@example.com', 'new2@example.com'])
        expect(ticket.cc_email[:cc_emails]).to eq(['existing@example.com', 'new1@example.com', 'new2@example.com'])
        expect(ticket.cc_email[:reply_cc]).to eq(['new1@example.com', 'new2@example.com'])
      end

      it 'should handle completely empty cc_email hash' do
        # Setup ticket with empty cc_email hash
        ticket.cc_email = {}
        cc_email_values = ['new1@example.com', 'new2@example.com']

        result = test_object.send(:update_cc_emails, ticket, cc_email_values)

        expect(result).to eq(['new1@example.com', 'new2@example.com'])
        expect(ticket.cc_email[:cc_emails]).to eq(['new1@example.com', 'new2@example.com'])
        expect(ticket.cc_email[:reply_cc]).to eq(['new1@example.com', 'new2@example.com'])
      end
    end

      context 'when cc_email has missing keys (Array conversion fix)' do
      it 'should handle missing reply_cc key' do
        ticket.cc_email = { cc_emails: ['admin@company.com'] }
        cc_email_values = ['user@company.com']

        result = test_object.send(:update_cc_emails, ticket, cc_email_values)

        expect(result).to eq(['user@company.com'])
        expect(ticket.cc_email[:cc_emails]).to eq(['admin@company.com', 'user@company.com'])
        expect(ticket.cc_email[:reply_cc]).to eq(['user@company.com'])
      end

      it 'should handle missing cc_emails key' do
        ticket.cc_email = { reply_cc: ['manager@company.com'] }
        cc_email_values = ['support@company.com']

        result = test_object.send(:update_cc_emails, ticket, cc_email_values)

        expect(result).to eq(['support@company.com'])
        expect(ticket.cc_email[:cc_emails]).to eq(['support@company.com'])
        expect(ticket.cc_email[:reply_cc]).to eq(['manager@company.com', 'support@company.com'])
      end

      it 'should handle nil values without crashing' do
        ticket.cc_email = { cc_emails: ['team@company.com'], reply_cc: nil }
        cc_email_values = ['lead@company.com']

        result = test_object.send(:update_cc_emails, ticket, cc_email_values)

        expect(result).to eq(['lead@company.com'])
        expect(ticket.cc_email[:cc_emails]).to eq(['team@company.com', 'lead@company.com'])
        expect(ticket.cc_email[:reply_cc]).to eq(['lead@company.com'])
      end

      it 'should trigger next condition when all emails already exist (Array conversion path)' do
        # Setup ticket with existing emails that match cc_email_values exactly
        ticket.cc_email = { cc_emails: ['existing@example.com'], reply_cc: ['existing@example.com'] }
        cc_email_values = ['existing@example.com']  # Same emails already exist

        result = test_object.send(:update_cc_emails, ticket, cc_email_values)

        # Should return empty array since no new emails were added (next condition triggered)
        expect(result).to eq([])
        expect(ticket.cc_email[:cc_emails]).to eq(['existing@example.com'])  # Unchanged
        expect(ticket.cc_email[:reply_cc]).to eq(['existing@example.com'])   # Unchanged
      end
    end
    end

    context 'when er_wf_sep_observability feature flag is disabled' do
      before do
        allow(Account.current).to receive(:er_wf_sep_observability?)
          .and_return(false)
      end

      it 'causes error when nil values are passed to array operations in original behavior' do
        # Setup ticket with nil values that would cause the original code to crash
        ticket.cc_email = { cc_emails: ['existing@example.com'], reply_cc: nil }
        cc_email_values = ['new@example.com']

        # Original behavior: nil - array operation raises "no implicit conversion of nil into Array"
        expect do
          test_object.send(:update_cc_emails, ticket, cc_email_values)
        end.to raise_error(TypeError, /no implicit conversion of nil into Array/)
      end

      it 'works fine when all keys have proper array values in original behavior' do
        # Setup ticket with proper array values (original code works fine)
        ticket.cc_email = { cc_emails: ['existing@example.com'], reply_cc: ['reply@example.com'] }
        cc_email_values = ['new@example.com']

        # Should NOT raise any errors
        expect do
          result = test_object.send(:update_cc_emails, ticket, cc_email_values)
          expect(result).to eq(['new@example.com'])
        end.not_to raise_error
      end

      it 'should trigger next condition when all emails already exist (original path)' do
        # Setup ticket with existing emails that match cc_email_values exactly
        ticket.cc_email = { cc_emails: ['existing@example.com'], reply_cc: ['existing@example.com'] }
        cc_email_values = ['existing@example.com']  # Same emails already exist

        result = test_object.send(:update_cc_emails, ticket, cc_email_values)

        # Should return empty array since no new emails were added (next condition triggered)
        expect(result).to eq([])
        expect(ticket.cc_email[:cc_emails]).to eq(['existing@example.com'])  # Unchanged
        expect(ticket.cc_email[:reply_cc]).to eq(['existing@example.com'])   # Unchanged
      end
    end
  end
end
