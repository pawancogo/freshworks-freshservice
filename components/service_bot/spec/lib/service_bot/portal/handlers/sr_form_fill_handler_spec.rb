# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Portal::Handlers::SrFormFillHandler, type: :unit do
  # Define test data
  let(:params) { { 'key' => 'value' }.with_indifferent_access }
  let(:template_params) do
    {
      message: 'Please fill out the form for your request.',
    }.with_indifferent_access
  end

  subject(:handler) { described_class.new(params, template_params) }

  describe '#content' do
    it 'returns a hash with summary_text, type, and empty items' do
      content_output = handler.send(:content)

      expect(content_output).to be_a(Hash)
      expect(content_output[:summary_text]).to eq(template_params[:message])
      expect(content_output[:type]).to eq('ticket')
      expect(content_output[:items]).to eq([])
    end

    context 'when template_params[:message] is empty' do
      let(:template_params) { { message: '' }.with_indifferent_access }

      it 'sets summary_text to an empty string' do
        expect(handler.send(:content)[:summary_text]).to eq('')
      end
    end

    context 'when template_params[:message] is nil' do
      let(:template_params) { { message: nil }.with_indifferent_access }

      it 'sets summary_text to nil' do
        expect(handler.send(:content)[:summary_text]).to be_nil
      end
    end
  end
end
