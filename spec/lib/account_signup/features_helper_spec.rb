# frozen_string_literal: true
RSpec.describe AccountSignup::FeaturesHelper do

  describe "#perform_feature_actions" do
    let(:account) { @account }
    let(:cloud_type_params) { { name: 'ESM', template_type: 'hr' } }
    let(:object) { AccountSignup::Executor.new(params: { cloud_type: cloud_type_params }).extend(described_class) }

    context "when msp_website_signup is true" do
      let(:account) { @account }
      let(:cloud_type_params) { { name: 'ITSM', template_type: 'it', msp: true } }
      before do
        allow(object).to receive(:account).and_return(account)
        allow(account).to receive(:msp_website_signup=).and_return(true)
        allow(account).to receive(:seed_fs_features).and_return(true)
        allow(object).to receive(:cloud_type_params).and_return(cloud_type_params)
      end

      it "sets msp_website_signup to true" do
        expect(account).to receive(:msp_website_signup=).with(true)
        object.send(:populate_features)
      end

      it "seeds fs features" do
        expect(account).to receive(:seed_fs_features)
        object.send(:populate_features)
      end

      it "reloads features" do
        expect(account.features).to receive(:reload)
        object.send(:populate_features)
      end
    end

    context "when msp_website_signup is false" do
      let(:account) { @account }
      let(:cloud_type_params) { { name: 'ESM', template_type: 'it', msp: false } }
      before do
        allow(object).to receive(:account).and_return(account)
        allow(account).to receive(:msp_website_signup=).and_return(true)
        allow(account).to receive(:seed_fs_features).and_return(true)
        allow(object).to receive(:cloud_type_params).and_return(cloud_type_params)
      end

      it "seeds fs features" do
        expect(account).to receive(:seed_fs_features)
        object.send(:populate_features)
      end

      it "reloads features" do
        expect(account.features).to receive(:reload)
        object.send(:populate_features)
      end
    end

    # test for enable_ma_msp
    context "when ma_msp is true" do
      let(:account) { @account }
      let(:cloud_type_params) { { name: 'ESM', template_type: 'it' } }
      let(:object) { AccountSignup::Executor.new(params: { cloud_type: cloud_type_params, ma_msp: true }).extend(described_class) }
      before do
        allow(object).to receive(:account).and_return(account)
        allow(account).to receive(:add_feature).and_return(true)
        allow(object).to receive(:cloud_type_params).and_return(cloud_type_params)
      end

      it "adds multi_account_msp feature" do
        expect(account).to receive(:add_feature).with(:multi_account_msp)
        object.send(:populate_features)
      end
    end

    context "when ma_msp is false" do

      let(:cloud_type_params) { { name: 'ESM', template_type: 'it' } }
      let(:object) { AccountSignup::Executor.new(params: { cloud_type: cloud_type_params, ma_msp: false }).extend(described_class) }
      before do
        allow(object).to receive(:account).and_return(account)
        allow(account).to receive(:add_feature).and_return(true)
        allow(object).to receive(:cloud_type_params).and_return(cloud_type_params)
      end

      it "does not add multi_account_msp feature" do
        expect(account).not_to receive(:add_feature).with(:multi_account_msp)
        object.send(:populate_features)
      end
    end

    context "enable_ma_msp" do
    end
  end
end
