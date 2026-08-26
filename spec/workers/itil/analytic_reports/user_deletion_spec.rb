# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Itil::AnalyticReports::UserDeletion do
  let(:worker) { described_class.new }

  describe '#perform' do
    context 'when user deletion triggered' do
      it 'JWT token should have tenantId information' do
        args = {id: 12, email: Faker::Internet.email}
        worker.perform(args)
        token_payload = JWT.decode(worker.send(:get_user_deletion_token), WorkspaceStrategies::Helpers::Analytics.fetch('client_secret')).first
        expect(token_payload['tenantId']).to eql(@account.id)
        expect(token_payload['userId']).to eql(args[:id])
        expect(token_payload['email']).to eql(args[:email])
      end
    end
  end
end
