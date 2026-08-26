require_relative '../../spec_helper'

describe Cmdb::BarcodeController do
	include Integrations::AppsUtil
	include Itil::PlaceHoldersHelper
	include Cmdb::CmdbTestHelper
	include Cmdb::ProductHelper
	include Cmdb::RedisClearHelper

	setup :activate_authlogic

	before do
		remove_total_asset_key(@account)
		@account.reload
	end

  	let(:hardware_type) { @account.ci_types.hardware }

	describe "bulk_barcodes" do

		before do
			@account.reload
	    	login_admin
			allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
			allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
			allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
		    installing_application = Integrations::Application.available_apps(@account.id).find(Integrations::Application.find_by(name: "asset_label_designer").id)
			params = {
		      :configs => {
			        "label_width"=>"4", 
			        "label_height"=>"2", 
			        "labels_per_row"=>"10", 
			        "space_between_labels"=>"20",
			        "ald_barcode_values"=>"{\"x\":84,\"y\":3,\"H\":133,\"W\":200}", 
        'ald_qrcode_values' => '',
			        "ald_text_values"=>"{\"x\":60,\"y\":145,\"H\":40,\"W\":268,\"text_value\":\"{{asset.display_name}} - {{asset.asset_tag}}\"}", 
			        "ald_image_values"=>""
		      }
    		}
			@installed_application = @account.installed_applications.find_by(application_id: installing_application)
			if @installed_application.blank?
				@installed_application = Integrations::InstalledApplication.new()
				@installed_application.application = installing_application
				@installed_application.account = @account
			end
			@installed_application.set_configs params[:configs]
			@installed_application.configs[:inputs] = ActionController::Parameters.new(params[:configs])
			@installed_application.save
			@ci = create_config_item(ci_type_id: @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:computer]).id)
	  	end

		it "should print bulk barcodes - default configurations" do
			barcode_image_url = "data:image/png;base64," + Base64.encode64(Barby::Code128B.new(@ci.asset_tag).to_png(:height => 133, :margin => 0))
			post :bulk_barcodes, :format => 'json', params: { :id => @ci.display_id }
			expect(response).to be_successful
			response_json = JSON.parse(response.body)
			expect(response_json["barcode_data"]["barcodes"][0]["image_url"]).to be_eql(barcode_image_url)
			expect(response_json["barcode_data"]["barcodes"][0]["asset_value"]).to be_eql(@ci.asset_tag)
    	end

  it 'should print bulk barcodes - QR Code configurations' do
    @installed_application.configs[:inputs] = ActionController::Parameters.new({
      'label_width' => '4',
      'label_height' => '2',
      'labels_per_row' => '10',
      'space_between_labels' => '20',
      'ald_barcode_values' => '',
      'ald_qrcode_values' => "{\"x\":119,\"y\":14,\"H\":100,\"W\":100}",
      'ald_text_values' => "{\"x\":60,\"y\":145,\"H\":40,\"W\":268,\"text_value\":\"{{asset.display_name}} - {{asset.asset_tag}}\"}",
      'ald_image_values' => ''
    })
    @installed_application.save
    barcode_image_url = 'data:image/png;base64,' + Base64.encode64(Barby::QrCode.new(@ci.asset_tag, size: 4).to_png(xdim: 5, height: 100, margin: 0))
    post :bulk_barcodes, format: 'json', params: { id: @ci.display_id }
    expect(response).to be_successful
    response_json = JSON.parse(response.body)
    expect(response_json['barcode_data']['barcodes'][0]['image_url']).to be_eql(barcode_image_url)
    expect(response_json['barcode_data']['barcodes'][0]['asset_value']).to be_eql(@ci.asset_tag)
  end

    	it "should print bulk barcodes of all text values" do
    		@installed_application.configs[:inputs] = ActionController::Parameters.new({
			        "label_width"=>"4", 
			        "label_height"=>"2", 
			        "labels_per_row"=>"10", 
			        "space_between_labels"=>"20",
			        "ald_barcode_values"=>"{\"x\":84,\"y\":3,\"H\":133,\"W\":200}", 
			        "ald_text_values"=>"{\"x\":60,\"y\":145,\"H\":40,\"W\":268,\"text_value\":\"#{asset_place_holders_to_attr_name.map {|key,value| key }.join(',')}\\n\"}", 
			        "ald_image_values"=>""
		    })
    		@installed_application.save
    		serial_number_attr = "serial_number_#{hardware_type.id}"
    		ip_address_attr = "computer_ip_address_#{@ci.ci_type_id}"
    		@ci.update({"#{serial_number_attr}" => "TEST1234", "#{ip_address_attr}" => "192.168.0.1"})
    		post :bulk_barcodes, :format => 'json', params: { :id => @ci.display_id }
    		response_json = JSON.parse(response.body)
			expect(response_json["barcode_data"]["barcodes"][0]["asset_value"]).to be_eql(@ci.asset_tag)
			@ci.reload
			expect(response_json["barcode_data"]["barcodes"][0]["txt_val"]).to include(@ci.name.to_s,@ci.asset_tag.to_s,@ci.used_by.to_s,@ci.agent_name.to_s,@ci.location_name.to_s,@ci.levelfield_values[serial_number_attr].to_s,@ci.levelfield_values[ip_address_attr].to_s,@ci.department_name.to_s)
    	end

    	it "should print bulk barcodes of multiple cis" do
    		cis = []
    		5.times do 
    			cis << create_config_item
    		end
    		post :bulk_barcodes, :format => 'json', params: { :ids => cis.map{ |ci| ci.display_id } }
    		response_json = JSON.parse(response.body)
    		expect(response_json["barcode_data"]["barcodes"].count).to be_eql(cis.count)
    		ci_tags = cis.map {|ci| ci.asset_tag}
    		response_elements = response_json["barcode_data"]["barcodes"].map { |element| element["asset_value"] }
    		expect(ci_tags).to match_array response_elements
    	end

    	it "should print default barcode if asset_label_designer app not installed" do
    		@installed_application && @installed_application.destroy
    		post :bulk_barcodes, :format => 'json', params: { :id => @ci.display_id }
    		response_json = JSON.parse(response.body)
    		expect(response_json["barcode_data"]["barcodes"][0]["asset_value"]).to be_eql(@ci.asset_tag)
    	end
	end
end
