require 'spec_helper'

describe Integrations::Cti::ScreenPopController  do
  include TicketHelper
  include AttachmentHelper
  include IntegrationsHelper
  include APIHelper

  setup :activate_authlogic

  before do
    stub_attachment_virus_check
    @user = add_test_agent(@account)
    @new_user = FactoryBot.build(:user, avatar_attributes: { content: fixture_file_upload('image4kb.png',
                                  'image/png')},
                                name: 'Test user',
                                email: Faker::Internet.email,
                                time_zone: 'Chennai',
                                delta: 1,
                                deleted: 0,
                                blocked: 0,
                                customer_id: nil,
                                language: 'en')
    @new_user.save
    @ticket = create_ticket({ requester_id: @new_user.id, status: 2 })
  end

  before(:each) do
    log_in(@user)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
  end

  it 'should dial' do
    stub_request(:get, 'https://freshworks.com/freshservice/').to_return( body: '', headers: { content_type: 'application/json' }, status: 200)
    @installed_app = create_installed_applications({ account_id: @account.id, application_name: 'cti', configs: { inputs: {'click_to_dial' => '1', 'cti_ctd_url' => 'https://freshworks.com/freshservice/', 'cti_ctd_req_auth' => '0', 'cti_ctd_encoding' => 'application/json', 'cti_ctd_method' => 'get'} } })
    params = { ticket_id: @ticket.display_id, requester_number: '0123456789'}
    post :click_to_dial, params
    expect(response.status).to eq(200)
    @installed_app.destroy
  end

  it 'should render error if feature is not enabled' do
    @installed_app = create_installed_applications({ account_id: @account.id, application_name: 'cti', configs: { inputs: {'click_to_dial' => '0', 'cti_ctd_url' => 'https://freshworks.com/freshservice/', 'cti_ctd_req_auth' => '0', 'cti_ctd_encoding' => 'application/json', 'cti_ctd_method' => 'get'} } })
    params = { ticket_id: @ticket.display_id, requester_number: '0123456789'}
    post :click_to_dial, params
    expect(json[:message]).to eq('Cti Integration/Softphone feature is not enabled')
    expect(response.status).to eq(404)
    @installed_app.destroy
  end

  it 'should dial with API key' do
    stub_request(:get, 'https://freshworks.com/freshservice/').to_return( body: '', headers: { content_type: 'application/json' }, status: 200)
    @installed_app = create_installed_applications({ account_id: @account.id, application_name: 'cti', configs: { inputs: {'click_to_dial' => '1', 'cti_ctd_url' => 'https://freshworks.com/freshservice/', 'cti_ctd_req_auth' => '1', 'cti_ctd_encoding' => 'application/json', 'cti_ctd_method' => 'get', 'cti_ctd_api' => 'P5zPNdjfF6nS32JPS6GK'} } })
    params = { ticket_id: @ticket.display_id, requester_number: '0123456789'}
    post :click_to_dial, params
    expect(response.status).to eq(200)
    @installed_app.destroy
  end

  it 'should dial with basic auth' do
    stub_request(:get, 'https://freshworks.com/freshservice/').to_return( body: '', headers: { content_type: 'application/json' }, status: 200)
    @installed_app = create_installed_applications({ account_id: @account.id, application_name: 'cti', configs: { inputs: {'click_to_dial' => '1', 'cti_ctd_url' => 'https://freshworks.com/freshservice/', 'cti_ctd_req_auth' => '1', 'cti_ctd_encoding' => 'application/json', 'cti_ctd_method' => 'get', 'cti_ctd_user_name' => 'random', "password": "eFPg5+eOcpy+6schf0EcKAo+iFpfniwyN3kjPnZ4KBzI+XpOD2MF/rEsNF78\n++xszXHC8h0dG7qcVUVilFtdYKIS8GXHF5OB2r985kt3aRI3A13d5L3GPUVO\nyr6WxSzJ+1IeIA6cRTVPSbvnP3or/k6ahwG/iI05Y4GAVv6Q6sN46xVJslpj\nSR2OOmRXqBy6qtiTgsfOOEWcWZezdjDtOtYbjGNHTbbkHLXJFpppyvHTdeGf\nbFVjjlb6YWshYwKJ6pSDPKiPEpbyoPyqAhKTQKVTcuTeDa9r4JwOPpKew6IQ\nSuKRt+81fTBexnGuk5UrM4fH8JPxjhCHyTHGtzjDPg==\n"} } })
    params = { ticket_id: @ticket.display_id, requester_number: '0123456789'}
    post :click_to_dial, params
    expect(response.status).to eq(200)
    @installed_app.destroy
  end

end
