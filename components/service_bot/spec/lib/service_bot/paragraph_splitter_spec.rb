# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ServiceBot::ParagraphSplitter do
  describe '#sentence_with_ellipsis' do
    let(:paragraph) { 'Sample paragraph.' }
    let(:splitter) { ServiceBot::ParagraphSplitter.new(paragraph: paragraph) }

    context 'when index is not end nor zero' do
      context 'when sentence present' do
        it 'prepends and appends ellipsis' do
          sentence = 'This is a sample'
          expect(splitter.sentence_with_ellipsis(sentence, 1)).to eq('...This is a sample...')
        end
      end
      context 'when sentence not present' do
        it 'returns nil' do
          expect(splitter.sentence_with_ellipsis(' ', 1)).to be_nil
        end
      end
    end
  end
end
