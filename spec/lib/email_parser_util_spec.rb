# frozen_string_literal: true

require 'spec_helper'

describe EmailParserUtil, type: :unit do
  subject { Object.new.extend(EmailParserUtil) }

  describe '#compare_emails' do
    it 'returns true when emails match case-insensitively' do
      expect(subject.compare_emails('user@example.com', 'user@example.com')).to be true
      expect(subject.compare_emails('User@Example.com', 'user@example.com')).to be true
      expect(subject.compare_emails('USER@EXAMPLE.COM', 'user@example.com')).to be true
    end

    it 'returns false when emails do not match' do
      expect(subject.compare_emails('user@example.com', 'other@example.com')).to be false
      expect(subject.compare_emails('user@example.com', 'user@other.com')).to be false
    end

    it 'returns false when first email is nil' do
      expect(subject.compare_emails(nil, 'user@example.com')).to be false
    end

    it 'returns false when second email is nil' do
      expect(subject.compare_emails('user@example.com', nil)).to be false
    end

    it 'returns false when both emails are nil' do
      expect(subject.compare_emails(nil, nil)).to be false
    end

    it 'returns false when second arg is not a string (casecmp? returns nil)' do
      expect(subject.compare_emails('user@example.com', 123)).to be false
    end
  end
end
