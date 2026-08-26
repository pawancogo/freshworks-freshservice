# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Itil::AnalyticReports::ReportsTransferAndUserDeletion do
  let(:worker) { described_class.new }
  it { is_expected.to be_retryable 3 }

  describe '#perform' do
    context 'when reports transfer and user deletion triggered' do
      it 'JWT token should have tenantId information' do
        user1 = add_test_agent(@account)
        user2 = add_test_agent(@account)
        args = {from_user: { id: user1.id, email: user1.email}, to_user_id: user2.id}
        worker.perform(args)
        token_payload = JWT.decode(worker.send(:analytics_auth_token), WorkspaceStrategies::Helpers::Analytics.fetch('client_secret')).first
        expect(token_payload['tenantId']).to eql(@account.id)
      end

      it 'should enqueue user deletion worker if reports transfer successful' do
        user1 = add_test_agent(@account)
        user2 = add_test_agent(@account)
        args = {from_user: { id: user1.id, email: user1.email}, to_user_id: user2.id}
        job_count = 0
        Sidekiq::Testing.fake! do
          worker.perform(args)
          Sidekiq::Queues.jobs_by_queue['bulk_actions']&.each do |job|
            job_count += 1 if job['class'] == 'Itil::AnalyticReports::UserDeletion'
          end
          expect(job_count).to eq(1)
        end
      end

      it 'should not enqueue user deletion worker if reports transfer fails' do
        user1 = add_test_agent(@account)
        user2 = add_test_agent(@account)
        args = {from_user: { id: user1.id, email: user1.email}, to_user_id: user2.id}
        job_count = 0
        stub_request(:post, Itil::AnalyticReports::AuthHelper::TRANSFER_OWNERSHIP_URL).to_return(status: 500)
        Sidekiq::Testing.fake! do
          expect { worker.perform(args) }.to raise_error { |error| expect(error).to be_a(StandardError) }
          Sidekiq::Queues.jobs_by_queue['bulk_actions']&.each do |job|
            job_count += 1 if job['class'] == 'Itil::AnalyticReports::UserDeletion'
          end
          expect(job_count).to eq(0)
        end
      end
    end
  end
end
