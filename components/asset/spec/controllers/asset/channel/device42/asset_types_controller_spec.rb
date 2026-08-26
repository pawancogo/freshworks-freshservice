# frozen_string_literal: true
require_relative('../../../../spec_helper')
require_relative '../../shared_examples_asset_types_controller_spec.rb'
RSpec.describe Asset::Channel::Device42::AssetTypesController, type: :controller, v2_controller: true do
  routes { Asset::Engine.routes }
  include(Asset::AssetTypesTestHelper)
  include(Cmdb::CmdbTestHelper)
  include(Cmdb::ProductHelper)
  include(JsonPattern)
  before  { setup }

  include_examples 'index action specs'

  it('index with link header') do
    per_page = 5
    get(:index, controller_params(per_page: per_page))
    assert_response(200)
    expect((JSON.parse(response.body)['asset_types'].count == per_page)).to(be_truthy)
    expect(response.headers['Link']).to(eq("<http://#{@request.host}/api/channel/device42/asset_types?per_page=#{per_page}&page=2>; rel=\"next\""))
  end
end
