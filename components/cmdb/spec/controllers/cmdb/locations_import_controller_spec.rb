require_relative '../../spec_helper'

describe Cmdb::LocationsImportController do
  include Cmdb::CmdbTestHelper

  setup :activate_authlogic

  before do
    @account.reload
    login_admin
  end

  let(:csv_headers) { ["Location Name", "Parent Location", "Contact Name", "Email", "Phone", "Line1", "Line2", "City", "State", "Country", "ZipCode"] }
  let(:csv_file_name) { "locations_import.csv" }
  let(:temp_directory) { "./spec/fixtures/files" }
  let(:csv_file_location) { "#{temp_directory}/#{csv_file_name}" }
  let(:file_obj) { ActionDispatch::Http::UploadedFile.new({:filename => csv_file_name,:tempfile => File.new(csv_file_location)}) }

  describe "#show_import" do

    it "should generate CSV from the locations list when there is no Import running" do
      destoy_locations
      get :show_import, :format => 'html'
      expect(response).to be_successful
      expect(response).to render_template(:partial => "cmdb/locations_import/_new_import")
    end

    it "should render status page when import is in progress" do
      destoy_locations
      location_name = "Location-With-Same-Name"
      csv_values = [[location_name, "Hyderabad/Cyber City", "", "", "", "", "", "", "", "Hyderabad", "500059"]]
      create_csv_file(csv_file_location, csv_headers, csv_values)
      post :create, :format => 'html', params: { :commit => "Import", :type => "locations", :file => file_obj }
      post :create, format: 'html', params: { commit: "Import", type: "locations", fields: { "0": "0", "1": "1", "2": "2", "3": "3", "4": "4", "5": "5", "6": "6", "7": "7", "8": "8", "9": "9", "10": "10" } }
      expect(response).to be_successful
      get :show_import, :format => 'html'
      expect(response).to be_successful
      expect(response).to render_template(:partial => "cmdb/locations_import/_status_page")
    end

  end

  describe "#create" do
    after(:each) do
      File.delete(csv_file_location) if File.exist?(csv_file_location)
    end

    it "should not create a New Import without csv file" do
      post :create, :format => 'html', params: { :commit => "Import", :type => "locations" }
      expect(response).not_to be_successful
      expect(response.body).to match(I18n.t(:'cmdb.import.flash.no_file'))
    end

    it "should show invalid file error on empty csv file" do
      create_csv_file(csv_file_location,[],[])
      post :create, :format => 'html', params: { :commit => "Import", :type => "locations", :file => file_obj }
      expect(response).not_to be_successful
      expect(response.body).to match(I18n.t(:'cmdb.import.flash.empty_file'))
    end

    it "should show invalid headers error on csv file contains invalid headers" do
      location_name = "Sample-Location"
      modified_headers = csv_headers
      modified_headers[0] = ""
      csv_values = [[ location_name, "Cyber City", "", "", "", "", "", "", "", "Hyderabad", "" ]]
      create_csv_file(csv_file_location, modified_headers, csv_values)
      post :create, :format => 'html', params: { :commit => "Import", :type => "locations", :file => file_obj }
      expect(response).not_to be_successful
      expect(response.body).to match(I18n.t(:'cmdb.import.flash.file_header_error'))
    end

    it "should show error if file have more records" do
      csv_values = []
      random_string = Faker::Lorem.sentence(word_count: 100)
      tmp_arr = [ "#{random_string}", "#{random_string}", "#{random_string}", "#{random_string}", "#{random_string}", "#{random_string}", "#{random_string}", "#{random_string}", "#{random_string}", "#{random_string}", "#{random_string}" ]
      (1..2002).each { |i| csv_values << tmp_arr}
      create_csv_file(csv_file_location, csv_headers, csv_values)
      post :create, :format => 'html', params: { :commit => "Import", :type => "locations", :file => file_obj }
      expect(response).not_to be_successful
      expect(response.body).to match(I18n.t(:'cmdb.import.flash.file_size_greater'))
    end

    it "should show error if the file invalid format" do
      file = ActionDispatch::Http::UploadedFile.new({:filename => "invalid_import_format.csv",:tempfile => File.new("#{temp_directory}/invalid_import_format.csv")})
      post :create, :format => 'html', params: { :commit => "Import", :type => "locations", :file => file }
      expect(response).not_to be_successful
      expect(response.body).to match(I18n.t(:'cmdb.import.flash.wrong_format'))
    end

    it "should update location with same name" do
      location_name = "Location-With-Same-Name"
      csv_values = [[ location_name, "Hyderabad/Cyber City", "", "", "", "", "", "", "", "Hyderabad", "500059" ]]
      create_csv_file(csv_file_location, csv_headers, csv_values)
      location = @account.cmdb_locations.create(:name=>location_name)
      post :create, :format => 'html', params: { :cmdb_config_location => { :commit => "Import", :type => "locations", :file => file_obj} }
      csv_values = [[ location_name, "Hyderabad/Cyber City", "", "", "", "", "", "", "", "Hyderabad", "500060"]]
      create_csv_file(csv_file_location, csv_headers, csv_values)
      post :create, :format => 'html', params: { :cmdb_config_location => { :commit => "Import", :type => "locations", :file => file_obj} }
      locations = @account.reload.cmdb_locations.reload.where(name: location_name)
      expect(locations.count).to eq(1)
    end

    it "should show error if the fields are empty" do
      location_name = "Location-Name"
      csv_values = [[ location_name, "Hyderabad/Cyber City", "", "", "", "", "", "", "", "Hyderabad", "500059" ]]
      create_csv_file(csv_file_location, csv_headers, csv_values)
      post :create, :format => 'html', params: { :commit => "Import", :type => "locations", :file => file_obj }
      post :create, :format => 'html', params: { :commit => "Import", :type => "locations" }
      expect(response).not_to be_successful
      expect(response.body).to match(I18n.t(:'cmdb.import.flash.failure'))
    end

    it "should create a New Location Import" do
      location_name = "Location-With-Same-Name"
      csv_values = [[ location_name, "Hyderabad/Cyber City", "", "", "", "", "", "", "", "Hyderabad", "500059" ]]
      create_csv_file(csv_file_location, csv_headers, csv_values)
      prev_job_count = Sidekiq::Queues.jobs_by_queue['app_import'].count
      post :create, :format => 'html', params: { :commit => "Import", :type => "locations", :file => file_obj }
      post :create, format: 'html', params: { commit: "Import", type: "locations", fields: { "0": "0", "1": "1", "2": "2", "3": "3", "4": "4", "5": "5", "6": "6", "7": "7", "8": "8", "9": "9", "10": "10" } }
      expect(response).to be_successful
      expect(Sidekiq::Queues.jobs_by_queue['app_import'].count).to eql(prev_job_count + 1)
      expect(@account.cmdb_locations).not_to be_nil
      get :status_message, :format => 'json'
      expect(response).to be_successful
      expect(response.body).to match(/true/)
    end

    it "should show error name is too long" do
      destoy_locations
      Sidekiq::Testing.inline! do
        random_string = Faker::Lorem.sentence(word_count: 300)
        csv_values = [[ random_string, "Hyderabad/Cyber City", "", "test@test.com", "", "", "", "", "", "Hyderabad", "500059" ]]
        create_csv_file(csv_file_location, csv_headers, csv_values)
        post :create, :format => 'html', params: { :commit => "Import", :type => "locations", :file => file_obj }
        post :create, format: 'html', params: { commit: "Import", type: "locations", fields: { "0": "0", "1": "1", "2": "2", "3": "3", "4": "4", "5": "5", "6": "6", "7": "7", "8": "8", "9": "9", "10": "10" } }
        get :status_message, :format => 'json'
        expect(response).to be_successful
        json_response = JSON.parse(response.body)
        expect(json_response).not_to be_nil
        expect(json_response["status"]).not_to be_nil
        expect(json_response["import_status"].try(:[], "total")).not_to be_nil
        expect(json_response["import_status"].try(:[], "failed")).not_to be_nil
      end
    end

    it "should show error parent name is too long" do
      destoy_locations
      Sidekiq::Testing.inline! do
        random_string = Faker::Lorem.sentence(word_count: 300)
        csv_values = [[ "location", random_string, "", "test@test.com", "", "", "", "", "", "Hyderabad", "500059" ]]
        create_csv_file(csv_file_location, csv_headers, csv_values)
        post :create, :format => 'html', params: { :commit => "Import", :type => "locations", :file => file_obj }
        post :create, format: 'html', params: { commit: "Import", type: "locations", fields: { "0": "0", "1": "1", "2": "2", "3": "3", "4": "4", "5": "5", "6": "6", "7": "7", "8": "8", "9": "9", "10": "10" } }
        get :status_message, :format => 'json'
        expect(response).to be_successful
        json_response = JSON.parse(response.body)
        expect(json_response).not_to be_nil
        expect(json_response["status"]).not_to be_nil
        expect(json_response["import_status"].try(:[], "total")).not_to be_nil
        expect(json_response["import_status"].try(:[], "failed")).not_to be_nil
      end
    end

    it "should create the location" do
      Sidekiq::Testing.inline! do
        csv_values = [[ "new_location", "India/Hyderabad", "", "test1@test1.com", "", "", "", "", "", "Hyderabad", "500059" ]]
        create_csv_file(csv_file_location, csv_headers, csv_values)
        post :create, :format => 'html', params: { :commit => "Import", :type => "locations", :file => file_obj }
        post :create, format: 'html', params: { commit: "Import", type: "locations", fields: { "0": "0", "1": "1", "2": "2", "3": "3", "4": "4", "5": "5", "6": "6", "7": "7", "8": "8", "9": "9", "10": "10" } }
        get :status_message, :format => 'json'
        expect(response).to be_successful
        json_response = JSON.parse(response.body)
        expect(json_response).not_to be_nil
        expect(json_response["status"]).not_to be_nil
        expect(json_response["import_status"].try(:[], "total")).not_to be_nil
        expect(json_response["import_status"].try(:[], "added")).not_to be_nil
      end
    end

    it "should update the location" do
      Sidekiq::Testing.inline! do
        csv_values = [[ "new_location", "India/Hyderabad", "", "test1@test1.com", "", "", "", "", "", "Hyderabad", "500059" ]]
        create_csv_file(csv_file_location, csv_headers, csv_values)
        post :create, :format => 'html', params: { :commit => "Import", :type => "locations", :file => file_obj }
        post :create, format: 'html', params: { commit: "Import", type: "locations", fields: { "0": "0", "1": "1", "2": "2", "3": "3", "4": "4", "5": "5", "6": "6", "7": "7", "8": "8", "9": "9", "10": "10" } }
        get :status_message, :format => 'json'
        expect(response).to be_successful
        json_response = JSON.parse(response.body)
        expect(json_response).not_to be_nil
        expect(json_response["status"]).not_to be_nil
        expect(json_response["import_status"].try(:[], "total")).not_to be_nil
        expect(json_response["import_status"].try(:[], "updated")).not_to be_nil
      end
    end

  end

  describe "#status_message" do
    it "should render json about the status of import" do
      get :status_message, :format => 'json'
      expect(response).to be_successful
      json_response = JSON.parse(response.body)
      expect(json_response).not_to be_nil
      expect(json_response["status"]).not_to be_nil
      expect(json_response["import_status"].try(:[], "total")).not_to be_nil
    end
  end

  def destoy_locations
    locations = @account.locations_import
    locations.destroy if locations.present?
  end

end
