# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe StatusPage::Migrations::AccountActivationService, type: :serviceobject do
  include UsersHelper

  describe '#call' do
    context 'when user is not found' do
      let(:user_email) { Faker::Internet.email }
      before do
        allow_any_instance_of(Account).to receive(:admin_email).and_return(user_email)
      end

      it 'logs an error' do
        expect(Rails.logger).to receive(:error).with("#{StatusPage::Migrations::Constants::LOG_ERROR} #{described_class.name} - User not found for email: #{user_email}")
        described_class.call
      end
    end

    context 'when user is found' do
      context 'when user is an active freshid user' do
        before do
          allow_any_instance_of(User).to receive(:active_freshid_user?).and_return(true)
        end

        it 'enqueues an activation email worker' do
          expect_any_instance_of(User).to receive(:deliver_admin_activation)
          described_class.call
        end
      end

      context 'when user is not an active freshid user' do
        before do
          allow_any_instance_of(User).to receive(:active_freshid_user?).and_return(false)
        end

        it 'enqueues an activation email worker' do
          expect_any_instance_of(User).to receive(:deliver_account_activation)
          described_class.call
        end

        context 'when an error occurs' do
          before do
            allow_any_instance_of(User).to receive(:deliver_account_activation).and_raise(StandardError.new('Error'))
          end

          it 'raises an exception' do
            expect { described_class.call }.to raise_error(StandardError)
          end
        end
      end
    end
  end
end
