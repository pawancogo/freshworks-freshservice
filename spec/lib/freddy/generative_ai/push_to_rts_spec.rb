# frozen_string_literal: true
require 'spec_helper'
RSpec.describe Freddy::GenerativeAi::PushToRts do
  describe '#call' do
    let(:params) do
      {
        "context": {
          "account_domain": "mock_domain",
          "user_id": "mock_id",
          "context_type": "mock_feature",
          "channel_name": "mock_channe;",
          "ti": "mock_ti"
        },
        "msg": "mock_msg"
      }
    end

    context "when calling call method" do
      it "calls Rts::Sender" do
        allow(Rts::Sender).to receive(:new).with(context: params[:context], message: params).and_return(double('RtsSender', call: nil))
        described_class.new(params: params).call
      end
    end
  end
end
