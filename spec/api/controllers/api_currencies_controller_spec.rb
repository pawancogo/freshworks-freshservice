require 'spec_helper'
RSpec.describe ApiCurrenciesController, type: :controller, v2_controller: true do
  before do
    setup
    stub_request(:get, 'https://www.ecb.europa.eu/stats/eurofxref/eurofxref-daily.xml')
    .to_return(
      status: 200,
              body: '<gesmes:Envelope xmlns:gesmes="http://www.gesmes.org/xml/2002-08-01" xmlns="http://www.ecb.int/vocabulary/2002-08-01/eurofxref">
                      <Cube><Cube time="2023-10-10"><Cube currency="USD" rate="1.1234"/></Cube></Cube>
                    </gesmes:Envelope>',
      headers: { 'Content-Type' => 'application/xml' }
    )
  end
  it "index" do
    get(:index, controller_params)
    assert_response(200)
  end
  it "index number of currencies" do
    Account.current.enable_vl_sep_hack_day!
    get(:index, controller_params)
    assert_response(200)
    json_data = JSON.parse(@response.body)
    expect(json_data["currencies"].length).to(eq(AccountConstants::CURRENCY_SYMBOLS.length))
    Account.current.clear_vl_sep_hack_day!
  end
  it "index without pula currency" do
    Account.current.clear_vl_sep_hack_day!
    get(:index, controller_params)
    assert_response(200)
    json_data = JSON.parse(@response.body)
    expect(json_data["currencies"].length).to(eq((AccountConstants::CURRENCY_SYMBOLS.length - 1)))
  end
  it "currency formats with invalid params" do
    get(:currency_formats, controller_params(:continent => "non-existent-continent"))
    assert_response(200)
    json_data = JSON.parse(@response.body)
    expect(json_data["currency_formats"].length).to(eq(0))
  end
  it "currency formats with no arg" do
    get(:currency_formats, controller_params)
    assert_response(200)
    json_data = JSON.parse(@response.body)
    expect((json_data["currency_formats"].length > 200)).to be_truthy
  end
  it "get with continent arg" do
    get(:currency_formats, controller_params(:continent => "europe"))
    assert_response(200)
    json_data = JSON.parse(@response.body)
    expect((json_data["currency_formats"].length > 0)).to be_truthy
  end

end
