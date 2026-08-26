# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ParserUtil do
  let(:parse_util_object) { Object.new.extend(ParserUtil) }
  let(:email) { Faker::Internet.email }
  let(:firstname) { Faker::Name.first_name }
  let(:lastname) { Faker::Name.last_name }

  describe '#extract_email' do
    context "when the email format is 'test@test.com'" do
      it 'email is extracted' do
        expect(parse_util_object.extract_email(email)).to eq(email)
      end
    end

    context "when the email format is '<test@test.com>'" do
      it 'email is extracted' do
        email_format = "<#{email}>"
        expect(parse_util_object.extract_email(email_format)).to eq(email)
      end
    end

    context "when the email format is 'firstname <test@test.com>'" do
      it 'email is extracted' do
        email_format = "#{firstname} <#{email}>"
        expect(parse_util_object.extract_email(email_format)).to eq(email)
      end
    end

    context "when the email format is 'firstname lastname <test@test.com>'" do
      it 'email is extracted' do
        email_format = "#{firstname} #{lastname} <#{email}>"
        expect(parse_util_object.extract_email(email_format)).to eq(email)
      end
    end
  end
end
