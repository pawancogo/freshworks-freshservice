# frozen_string_literal: true
require 'spec_helper'

describe ServiceBot::Actions::WhitelistedGroups do
  let(:params) { { channel_type: 'slack' } }
  let(:call_double) { double('Call') }
  subject { described_class.new(params) }

  before do
    allow(subject).to receive(:call).and_return(call_double)
  end

  describe '#response_body' do
    context 'when the call is successful' do
      before do
        allow(call_double).to receive(:success?).and_return(true)
        allow(call_double).to receive(:body).and_return('successful response body')
      end
      it 'returns the body of the call' do
        expect(subject.send(:response_body)).to eq('successful response body')
      end
    end

    context 'when the call is not successful' do
      before do
        allow(call_double).to receive(:success?).and_return(false)
      end
      it 'returns nil' do
        expect(subject.send(:response_body)).to be_nil
      end
    end
  end
end
