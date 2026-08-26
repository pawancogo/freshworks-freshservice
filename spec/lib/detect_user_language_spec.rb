# encoding: utf-8

require 'spec_helper'
RSpec.describe Helpdesk::DetectUserLanguage do

  TEST_LANGUAGES = {
    es: 'Feliz cumpleaños!',
    'ja-JP': 'みなさんにハッピーホリデー！',
    'ta-IN': 'இனிய புத்தாண்டு நல் வாழ்த்துக்கள்!'
  }

  before_all do
    @new_user = @account.users.create(FactoryBot.attributes_for(:user, :email => Faker::Internet.email))
  end
  
  it "should set the detected language if we support translations for that language" do
    msg_uuid = SecureRandom.uuid
    resp = {}
    resp[:status] = 200
    resp[:text] = {data: {detections: [[{confidence: 1, language: :es}]]}}.to_json
    allow_any_instance_of(HttpRequestProxy).to receive(:fetch_using_req_params).and_return(resp)
    Helpdesk::DetectUserLanguage.set_user_language!(@new_user, TEST_LANGUAGES[:es], msg_uuid)
    @new_user.language.to_sym.should be_eql(:es)
  end

  it "should set the detected hyphenated language if we support translations for that language" do
    msg_uuid = SecureRandom.uuid
    resp = {}
    resp[:status] = 200
    resp[:text] = {data: {detections: [[{confidence: 1, language: :ja}]]}}.to_json
    allow_any_instance_of(HttpRequestProxy).to receive(:fetch_using_req_params).and_return(resp)
    Helpdesk::DetectUserLanguage.set_user_language!(@new_user, TEST_LANGUAGES[:'ja-JP'], msg_uuid)
    @new_user.language.to_sym.should be_eql(:'ja-JP')
  end

  it "should set the account's default language if we do not support translation for that language" do
    Helpdesk::DetectUserLanguage.set_user_language!(@new_user, TEST_LANGUAGES[:"Na'vi"], nil)
    @new_user.language.to_sym.should be_eql(@account.language.to_sym)
  end

  it "should set the account's default language if any exception arises" do
    allow_any_instance_of(Google::APIClient).to receive(:execute).and_raise(StandardError)
    Helpdesk::DetectUserLanguage.set_user_language!(@new_user, TEST_LANGUAGES[:"Na'vi"], nil)
    @new_user.language.to_sym.should be_eql(@account.language.to_sym)
  end

end
