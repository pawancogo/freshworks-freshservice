# frozen_string_literal: true
require 'spec_helper'

RSpec.describe SurveyPreview, type: :mailer do

  before(:each) do
    @su = Account.current.surveys.new(name: Faker::Name.name, link_text: Faker::Name.name)
    @su.save
    @mock_smtp = MockSMTP.new
    allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(@mock_smtp)
  end

  after(:each) do
    @mock_smtp.clear_mails
  end

  it 'should invoke send preview' do
    preview_info = {config: {id: @su.id}, title: Faker::Name.name, token: Faker::Number.digit, to_email: Faker::Internet.email , user_name: Faker::Name.name}
    Sidekiq::Testing.inline! do
      described_class.send_with_sidekiq(:send_preview,  preview_info)
    end
  end

  it 'check if token raises error' do
    preview_info = {config: {id: @su.id}, title: Faker::Name.name, token: Faker::Number.digit.to_s, to_email: Faker::Internet.email , user_name: Faker::Name.name}
    expect { JWT.decode(preview_info[:token]) }.to raise_error(JWT::DecodeError)
    Sidekiq::Testing.inline! do
      described_class.send_with_sidekiq(:send_preview,  preview_info)
    end
  end

  it 'should reset email config upon job completion' do
    preview_info = {config: {id: @su.id}, title: Faker::Name.name, token: Faker::Number.digit, to_email: Faker::Internet.email , user_name: Faker::Name.name}
    Sidekiq::Testing.inline! do
      described_class.send_with_sidekiq(:send_preview,  preview_info)
    end
    expect(Thread.current[:email_config]).to be_nil
  end
end
