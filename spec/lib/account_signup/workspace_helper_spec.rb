# frozen_string_literal: true
RSpec.describe AccountSignup::WorkspaceHelper do
  let(:cloud_type_params) { { name: 'ESM', template_type: 'hr' } }
  let(:object) { AccountSignup::Executor.new(params: { cloud_type: cloud_type_params }).extend(described_class) }
  before do
    allow(object).to receive(:cloud_type_params).and_return(cloud_type_params)
  end

  describe '#workspace_name' do
    context 'when msp' do
      before do
        allow(object).to receive(:cloud_type_params).and_return({ name: 'ESM', template_type: 'hr', msp: true })
      end

      it 'returns My Team' do
        expect(object.send(:workspace_name)).to eq('My Team')
      end
    end

    context 'when not msp' do
      it 'returns the workspace name' do
        expect(object.send(:workspace_name)).to eq('HR')
      end
    end

    context 'when skipped' do
      let(:cloud_type_params) { { name: 'ESM', template_type: 'hr' } }
      before do
        object.instance_variable_set(:@skipped, true)
        allow(object).to receive(:cloud_type_params).and_return(cloud_type_params)
      end
      it 'returns the workspace name' do
        expect(object.send(:workspace_name)).to eq('My Team')
      end
    end
  end

  describe '#msp_or_skipped?' do
    context 'when msp' do
      let(:cloud_type_params) { { name: 'ITSM', template_type: 'it', msp: true } }
      it 'returns true' do
        expect(object.send(:msp_or_skipped?)).to eq(true)
      end
    end

    context 'when not msp' do
      it 'returns false' do
        expect(object.send(:msp_or_skipped?)).to eq(false)
      end
    end

    context 'when skipped' do
      let(:cloud_type_params) { { name: 'ESM', template_type: 'hr' } }
      before { object.instance_variable_set(:@skipped, true) }
      it 'returns true' do
        expect(object.send(:msp_or_skipped?)).to eq(true)
      end
    end
  end
end
