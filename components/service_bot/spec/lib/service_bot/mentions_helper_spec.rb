# frozen_string_literal: true

require 'spec_helper'

describe ServiceBot::MentionsHelper do
  let(:mentions_helper) { described_class.new(params: params) }

  describe '#input_text' do
    context 'when markdown_text is present' do
      let(:params) do
        {
          message: {
            content: {
              markdown_text: 'markdown_text value'
            }
          }
        }
      end

      it 'returns markdown_text' do
        expect(mentions_helper.send(:input_text)).to eq('markdown_text value')
      end
    end

    context 'when markdown_text is not available' do
      let(:params) do
        {
          message: {
            content: {
              text: 'fallback_text value'
            }
          }
        }
      end

      it 'returns fallback_text' do
        expect(mentions_helper.send(:input_text)).to eq('fallback_text value')
      end
    end
  end
end
