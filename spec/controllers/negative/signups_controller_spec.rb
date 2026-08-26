require 'spec_helper'

describe Support::SignupsController do

  before do
    @account = create_test_account
    @request.host = @account.full_domain
    @account.disable_support_v2
  end

  def signup_permission_denied(alignment: 'center', tag: '<br> ')
    "<div align= '#{alignment}'> #{I18n.t('flash.login.signup_permission_denied')}. #{tag}#{I18n.t('flash.login.contact_administrator')} </div>"
  end

  it 'should not create a new user' do
    post :create, params: { user: { email: '' } }
    expect(flash[:notice]).to eq(signup_permission_denied)
  end

  it 'should not create a new user when support v2 enabled' do
    allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
    post :create, params: { user: { email: '' } }
    expect(flash[:notice]).to eq(signup_permission_denied(alignment: 'right', tag: ''))
  end

  it "should not create a new user with an invalid email" do
    post :create, params: { :user => { :email => Faker::Lorem.sentence } }
    response.should render_template 'support/signups/new'
  end
end
