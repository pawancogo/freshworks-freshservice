# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Gchat::ThreadHelper, type: :unit do
  let(:space_msg) { 'spaces/AAAA/messages/threadRoot.replyMsg' }
  let(:space_msg_parent_style) { 'spaces/AAAA/messages/abc123.abc123' }

  describe '.parent_message?' do
    it 'returns true when channel_thread_id is blank' do
      expect(described_class.parent_message?(channel_message_id: space_msg, channel_thread_id: nil)).to be true
      expect(described_class.parent_message?(channel_message_id: space_msg, channel_thread_id: '')).to be true
    end

    it 'returns true when message id part cannot be derived (blank channel_message_id)' do
      expect(described_class.parent_message?(channel_message_id: nil, channel_thread_id: 'spaces/AAAA/threads/t1')).to be true
      expect(described_class.parent_message?(channel_message_id: '', channel_thread_id: 'spaces/AAAA/threads/t1')).to be true
    end

    it 'returns true when thread id segment is parent form (threadId.threadId)' do
      expect(
        described_class.parent_message?(
          channel_message_id: space_msg_parent_style,
          channel_thread_id: 'spaces/AAAA/threads/abc123'
        )
      ).to be true
    end

    it 'returns false when thread id segment is reply form (threadId != messageId)' do
      expect(
        described_class.parent_message?(
          channel_message_id: space_msg,
          channel_thread_id: 'spaces/AAAA/threads/threadRoot'
        )
      ).to be false
    end

    it 'returns false when message id has no dot (not two-part form)' do
      expect(
        described_class.parent_message?(
          channel_message_id: 'spaces/AAAA/messages/singleId',
          channel_thread_id: 'spaces/AAAA/threads/singleId'
        )
      ).to be false
    end

    it 'returns false when message id has more than two dot-separated parts' do
      expect(
        described_class.parent_message?(
          channel_message_id: 'spaces/AAAA/messages/a.b.c',
          channel_thread_id: 'spaces/AAAA/threads/a'
        )
      ).to be false
    end
  end

  describe '.resolve_channel_thread_id' do
    it 'returns channel_thread_id when present' do
      existing = 'spaces/AAAA/threads/existing'
      expect(
        described_class.resolve_channel_thread_id(
          channel_message_id: space_msg,
          channel_thread_id: existing
        )
      ).to eq(existing)
    end

    it 'returns channel_message_id when channel_thread_id blank and message id part is blank' do
      expect(
        described_class.resolve_channel_thread_id(
          channel_message_id: nil,
          channel_thread_id: nil
        )
      ).to be_nil

      expect(
        described_class.resolve_channel_thread_id(
          channel_message_id: '',
          channel_thread_id: nil
        )
      ).to eq('')
    end

    it 'derives threads path from messages path when thread id has two parts' do
      expect(
        described_class.resolve_channel_thread_id(
          channel_message_id: space_msg,
          channel_thread_id: nil
        )
      ).to eq('spaces/AAAA/threads/threadRoot')
    end

    it 'derives threads path when message id is a single segment (no dot in id part)' do
      path = 'spaces/AAAA/messages/onlySegment'
      expect(
        described_class.resolve_channel_thread_id(
          channel_message_id: path,
          channel_thread_id: nil
        )
      ).to eq('spaces/AAAA/threads/onlySegment')
    end

    it 'returns channel_message_id unchanged when path has no /messages/ segment to replace' do
      expect(
        described_class.resolve_channel_thread_id(
          channel_message_id: 'bareMessageId',
          channel_thread_id: nil
        )
      ).to eq('bareMessageId')
    end

    it 'returns channel_message_id when thread_part would be blank (leading dot in id)' do
      path = 'spaces/AAAA/messages/.orphan'
      expect(
        described_class.resolve_channel_thread_id(
          channel_message_id: path,
          channel_thread_id: nil
        )
      ).to eq(path)
    end

    it 'uses only the first dot segment as the thread key when message id has extra segments' do
      expect(
        described_class.resolve_channel_thread_id(
          channel_message_id: 'spaces/AAAA/messages/threadRoot.mid.extra',
          channel_thread_id: nil
        )
      ).to eq('spaces/AAAA/threads/threadRoot')
    end

    it 'treats empty channel_thread_id like nil and derives from message path' do
      expect(
        described_class.resolve_channel_thread_id(
          channel_message_id: space_msg,
          channel_thread_id: ''
        )
      ).to eq('spaces/AAAA/threads/threadRoot')
    end
  end
end
