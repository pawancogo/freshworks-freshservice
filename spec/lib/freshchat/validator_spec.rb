# frozen_string_literal: true
RSpec.describe Freshchat::Validator do
  let(:params) do
    {
      freshchat_account: {
        app_id: 'dummy_app_id',
        token: 'dummy_token'
      }
    }
  end

  describe '#call' do
    context 'when app_id is valid' do
      it 'send the domain' do
        domain_url = 'luffy.freshcat.com'
        validator_double = double('Validator', success?: true, body: {'account_domain' => domain_url})
        allow_any_instance_of(FreshchatProxy).to receive(:call).and_return(validator_double)
        expect(Freshchat::Validator.new(params: params.merge({region: 'poduseast1'})).call).to eq(domain_url)
      end
    end

    context 'when app id is invalid' do
      it 'does not send the domain' do
        validator_double = double('Validator', success?: false)
        allow_any_instance_of(FreshchatProxy).to receive(:call).and_return(validator_double)
        expect(Freshchat::Validator.new(params: params.merge({region: 'poduseast1'})).call).to be_nil
      end
    end
  end
end
