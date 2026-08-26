require 'spec_helper'

RSpec.describe Helpdesk::InlineAttachmentsController do
  include TicketHelper
  include AttachmentHelper
  include S3Helper

  setup :activate_authlogic

  before do
    stub_attachment_virus_check
    file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
    
    @test_ticket = create_ticket({ 
      :status => 2, 
      :attachments => { 
        :resource => file,
        :description => Faker::Lorem.characters(number: 10), 
        :attachable_type => "Ticket::Inline"
      } 
    })    
    @account.features.attachments_from_cdn&.destroy
  end

  before(:each) do
    @account.reload
    @account.make_current
    log_in(@agent)
    stub_attachment_virus_check
    stub_s3_writes
  end

  it "should show an inline attachment" do
    jwt_token = JWT.encode({ :id => @test_ticket.attachments.first.id, :domain => Account.current.full_domain, :type => 1}, Account.current.attachment_secret)
    get :get_url, params: { :token => jwt_token }
    response.should be_redirect
    response.body.should =~ /X-Amz-Signature/
    response.body.should =~ /attachment.txt/
  end

  it "should throw 422 for invalid inline attachment jwt token" do
    jwt_token = JWT.encode({ :id => @test_ticket.attachments.first.id, :domain => Account.current.full_domain, :type => 1}, Account.current.attachment_secret)
    jwt_token +=Faker::Lorem.characters(number: 10)
    get :get_url, params: { :token => jwt_token }
    response.status.should eql(422)
  end

  it "should throw 404 for invalid hash is passed in JWT token" do
    @request.host = AppConfig[:attachment][Rails.env][:domain][PodConfig['CURRENT_POD']]
    allow_any_instance_of(described_class).to receive(:private_inline?).and_return(true)
    allow_any_instance_of(described_class).to receive(:is_global_host?).and_return(true)
    get :get_url, params: { token: "eyJ0eXAiOiJKV1QiLCJhbGciOiJIUzI1NiJ9.eyJpZCI6M" }
    response.status.should eql(404)
  end

  it "should throw 404 for hash is passed without domain in JWT token" do
    jwt_token = JWT.encode({ id: @test_ticket.attachments.first.id, type: 1}, Account.current.attachment_secret)
    @request.host = AppConfig[:attachment][Rails.env][:domain][PodConfig['CURRENT_POD']]
    allow_any_instance_of(described_class).to receive(:private_inline?).and_return(true)
    allow_any_instance_of(described_class).to receive(:is_global_host?).and_return(true)
    get :get_url, params: { token: jwt_token }
    response.status.should eql(404)
  end

  it "should render 404 for invalid inline attachment jwt token for private inline enabled account" do
    jwt_token = JWT.encode({ id: @test_ticket.attachments.first.id, domain: Account.current.full_domain, type: 1 }, Account.current.attachment_secret)
    @request.host = AppConfig[:attachment][Rails.env][:domain][PodConfig['CURRENT_POD']]
    allow_any_instance_of(described_class).to receive(:private_inline?).and_return(true)
    allow_any_instance_of(described_class).to receive(:is_global_host?).and_return(true)
    allow_any_instance_of(described_class).to receive(:payload).and_return(nil)
    get :get_url, params: { token: jwt_token }
    response.status.should eql(404)
  end

  it "should redirect for valid inline attachment jwt token for private inline enabled account" do
    jwt_token = JWT.encode({ id: @test_ticket.attachments.first.id, domain: Account.current.full_domain, type: 1 }, Account.current.attachment_secret)
    @request.host = AppConfig[:attachment][Rails.env][:domain][PodConfig['CURRENT_POD']]
    allow_any_instance_of(described_class).to receive(:private_inline?).and_return(true)
    allow_any_instance_of(described_class).to receive(:is_global_host?).and_return(true)
    get :get_url, params: { token: jwt_token }
    response.status.should eql(302)
  end

  it "should throw 404 for invalid inline attachment id" do
    jwt_token = JWT.encode({ :id => @test_ticket.attachments.last.id + 10, :domain => Account.current.full_domain, :type => 1}, Account.current.attachment_secret)
    get :get_url, params: { :token => jwt_token }
    response.status.should eql(404)
  end
  
  it "should redirect incase private inline feature has been  enabled" do
    @request.host = AppConfig[:attachment][Rails.env][:domain][PodConfig['CURRENT_POD']]
    @account.features.private_inline.create
    jwt_token = JWT.encode({ :id => @test_ticket.attachments.first.id, :domain => Account.current.full_domain, :type => 1}, Account.current.attachment_secret)
    get :get_url, params: { :token => jwt_token }
    @account.features.private_inline.destroy
    response.should be_redirect
    get :get_url, params: { :token => jwt_token }
    response.should be_redirect
  end

  it "should render 422 for invalid shard" do
    @request.host = AppConfig[:attachment][Rails.env][:domain][PodConfig['CURRENT_POD']]
    jwt_token = JWT.encode({ id: @test_ticket.attachments.first.id, domain: Account.current.full_domain, type: 1}, Account.current.attachment_secret)
    shard_mapping = ShardMapping.find_by(account_id: Account.current.id)
    shard_mapping.shard_name = "dummy_shard"
    shard_mapping.save
    get :get_url, params: { :token => jwt_token }
    response.status.should eql(422)
    shard_mapping.shard_name = "shard_1"
    shard_mapping.save
  end
end
