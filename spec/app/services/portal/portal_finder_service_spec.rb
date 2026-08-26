# frozen_string_literal: true
describe Portal::FinderService, type: :service do

  before do
    allow_any_instance_of(Portal).to receive(:validate_cert_request_needed?).and_return(false)
    allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
    allow_any_instance_of(Client).to receive(:create_or_update_workspace_at_fid).and_return(true)
  end

  let(:portal_name) { Faker::Lorem.word }
  let(:portal) { Portal.create!({ name: portal_name, account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com" }) }
  let(:portal_id) { portal.id }
  let(:portal_finder_service) { Portal::FinderService.new }

  describe '#get_portal' do
    context 'when portal_id is provided' do
      it 'returns the portal with the given id' do
        expect(portal_finder_service.get_portal(portal.id)).to eq(portal)
      end
    end

    context 'when portal_id is not provided' do
      it 'returns the main portal from cache' do
        main_portal = @account.main_portal_from_cache
        expect(portal_finder_service.get_portal(nil)).to eq(main_portal)
      end
    end
  end
end
