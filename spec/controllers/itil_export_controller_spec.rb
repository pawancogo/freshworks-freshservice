# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ItilExportController do
  setup :activate_authlogic
  include WorkspaceHelper
  include Itil::ChangeHelper
  include Itil::ProblemHelper
  include Itil::ReleaseHelper
  include ConfigHelper

  @module_type = "problem"

  before_all do
    @module_type = "problem"
  end

  context "csv export" do

    before_all do
      @account.reload
      Resque.inline = false
    end

    it "should export as csv data based on closed_at filter" do
      login_admin
      problem_ids = []
      n = 2
      n.times do
        problem = create_problem
        generate_problem_cause(problem)
        generate_problem_impact(problem)
        generate_problem_symptoms(problem)
        problem.status = Itil::ProblemConstants::CLOSED
        problem.save(validate: false)
        update_problem_state(problem: problem, closed_at: Time.current)
        problem_ids << problem.id
      end
      open_problem = create_problem
      problem_ids << open_problem.id
      Sidekiq::Testing.inline! do
        post :export_csv, params: export_params({state_filter: 'closed_at'})
      end
      export_data = DataExport.where(source: DataExport::EXPORT_TYPE[:problem]).last
      flash[:info].should eql(I18n.t("export_data.problem_export.info"))
      export_data.should_not be_nil
      export_data.status.should be_eql(DataExport::EXPORT_STATUS[:completed])
      problems = @account.problems.where(id: problem_ids)
      csv_data = CloudAdapter::Storage.read(export_data.attachment.content.path, export_data.attachment.content.bucket_name, {region: PodConfig["GLOBAL_REGION"]})
      csv_array = CSV.parse(csv_data, headers: true)
      csv_array.count.should eql(n)
      headers = export_params.dig(:export_fields).invert.keys
      expect(headers).to match_array(csv_array.to_a.first)
      csv_array.each_with_index do |r, i|
        r['Problem Id'].should be_eql problems[i].display_id.to_s
        r['Subject'].should be_eql problems[i].subject
        r['Status'].should be_eql Itil::ProblemConstants::DEFAULT_STATUSES[3].capitalize
        r['Priority'].should be_eql Itil::ProblemConstants::PRIORITY_NAMES_BY_KEY[1].capitalize
      end
    ensure
      @account.problems.where(id: problem_ids).delete_all
    end
  end

  context 'ics export' do
    before do
      @module_type = 'change'
      login_admin
    end

    it 'should accept advanced data hash when change filters v2 is enabled' do
      exp_params = { module: 'itil_changes', export_type: 'change', filter: 'itil_changes', state_filter: 'created_at', start_date: Time.zone.now, end_date: (Time.zone.now + 2.days), advanced_data_hash: { 'all' => [{ 'condition' => 'status', 'operator' => 'is_in', 'value' => '1' }]}.to_json }
      post :export_ics, params: exp_params
      assert_response(200)
    end
  end

  def export_params(params = {})
    start_date = Date.parse((Time.current - 1.day).to_s).strftime("%d %b, %Y");
    end_date = Date.parse((Time.current).to_s).strftime("%d %b, %Y");
    {
      export_type:  @module_type,
      data_hash: "",
      state_filter: params.fetch(:state_filter, 'created_at'), date_filter: "30",
      start_date: "#{start_date}", end_date: "#{end_date}",
      export_fields: { display_id: 'Problem Id', subject: 'Subject', status_name: 'Status', priority_name: 'Priority' }
    }
  end

  context "ics export" do

    before_all do
      @account.reload
    end

    class Response
      attr_accessor :code, :body, :status

    def initialize(code = 200, body = {}, status = 200)
        @code = code
        @body = body
        @status = status
      end
    end

    before do
      @module_type = 'change'
      login_admin
      @change_ids = []
      n = 5
      n.times do
        change = create_change
        @change_ids << change.id
      end
    end

    def ics_export_params
      start_date = Date.parse((Time.current - 1.day).to_s).strftime("%d %b, %Y");
      end_date = Date.parse((Time.current).to_s).strftime("%d %b, %Y");
      {
        export_type:  @module_type,
        data_hash: "[{\"value\":\"six_months\",\"condition\":\"created_at\",\"operator\":\"is_greater_than\"}]",
        filter: "maintenance_window,blackout_window,cab_meeting,itil_changes",
        state_filter: 'created_at',
        date_filter: "30",
        start_date: "#{start_date}", end_date: "#{end_date}",
        export_fields: { display_id: 'Change Id', subject: 'Subject', status_name: 'Status', priority_name: 'Priority' }
      }
    end

    def search_response
      result_hash = { 'total' => @change_ids.count, 'results' => @change_ids }.to_json
      req_client = Response.new(200, result_hash, 200)
      return req_client
    end

    it "should fetch data from search client with adv filter" do
      Sidekiq::Worker.clear_all
      ics_export_params[:advanced_data_hash] = "{\"all\":[{\"value\":\"six_months\",\"condition\":\"created_at\",\"operator\":\"is_greater_than\"}]}"
      ics_export_params[:data_hash] = ""
      allow_any_instance_of(Itil::ItilEsFilter).to(receive(:initialize))
      allow_any_instance_of(SearchService::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(search_response)))
      Sidekiq::Testing.inline! do
        post :export_ics, params: ics_export_params
        assert_response(200)
      end
    end

    it "should fetch data from search client with basic filter" do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.inline! do
        post :export_ics, params: ics_export_params
        assert_response(200)
      end
    end
  end

  it_should_behave_like :ExportController

  shared_examples :additional_data_columns_condition do |export_type, method, additional_data_field|

    before_all { @user = add_new_user(@account) }

    before do
      @module_type = export_type
      login_admin
      @account.send(method).delete_all
      allow_any_instance_of(Export::ItilExporter).to receive(:remove_export_file).and_wrap_original do |meth, *args|
        @count = CSV.parse(File.read(args[0]), headers: true).size
        meth.call(*args)
      end
      allow_any_instance_of(Export::ItilExporter).to receive(:send_export_data_mail).and_return(true)
    end

    it "should export #{export_type} with #{export_type}_additional_data conditions" do
      params = export_params
      params[:start_date] = Time.zone.now - 1.day
      params[:end_date] = Time.zone.now + 1.day
      allow_any_instance_of(Export::ItilExporter).to receive(:sql_conditions).and_return([" (itil_#{export_type.pluralize}.deleted is NULL or itil_#{export_type.pluralize}.deleted = ?) and itil_#{export_type.pluralize}.account_id = ? and itil_#{export_type.pluralize}.created_at between ? and ? and itil_#{export_type}_additional_data.#{additional_data_field} in (?)", false, @account.id, params[:start_date], params[:end_date], [1]])
      10.times do
        item = send("create_#{export_type}", { requester_id: @user.id })
        additional_data = item.additional_data || item.build_additional_data
        additional_data.send("#{additional_data_field}=", "1")
        additional_data.save(validate: false)
      end

      Sidekiq::Testing.inline! do
        post :export_csv, params: params
      end

      export_data = DataExport.where(source: DataExport::EXPORT_TYPE[export_type.to_sym]).last
      flash[:info].should eql(I18n.t("export_data.#{export_type}_export.info"))
      export_data.should_not be_nil
      export_data.status.should be_eql(DataExport::EXPORT_STATUS[:completed])
      expect(@count).to eq(10)
    end

    it "should export #{export_type} without #{export_type}_additional_data conditions" do
      params = export_params
      params[:start_date] = Time.zone.now - 1.day
      params[:end_date] = Time.zone.now + 1.day
      10.times do
        send("create_#{export_type}", { requester_id: @user.id })
      end
      allow_any_instance_of(Export::ItilExporter).to receive(:sql_conditions).and_return([" (itil_#{export_type.pluralize}.deleted is NULL or itil_#{export_type.pluralize}.deleted = ?) and itil_#{export_type.pluralize}.account_id = ? and itil_#{export_type.pluralize}.created_at between ? and ?", false, @account.id, params[:start_date], params[:end_date]])

      Sidekiq::Testing.inline! do
        post :export_csv, params: params
      end

      export_data = DataExport.where(source: DataExport::EXPORT_TYPE[export_type.to_sym]).last
      flash[:info].should eql(I18n.t("export_data.#{export_type}_export.info"))
      export_data.should_not be_nil
      export_data.status.should be_eql(DataExport::EXPORT_STATUS[:completed])
      expect(@count).to eq(10)
    end
  end

  context '#Change Export' do
    (Itil::ChangeField::LOOKUP_FIELDS + Itil::ChangeField::GLOBAL_FIELD_COLUMNS.slice(:custom_lookup, :custom_text, :custom_dropdown).values.flatten).each do |f|
      it_behaves_like :additional_data_columns_condition, 'change', 'itil_changes', f
    end
  end

  context '#Problem Export' do
    Itil::ProblemField::GLOBAL_FIELD_COLUMNS.slice(:custom_text, :custom_dropdown, :nested_field).values.flatten.each do |f|
      it_behaves_like :additional_data_columns_condition, 'problem', 'problems', f
    end
  end

  context '#Release Export' do
    Itil::ReleaseField::GLOBAL_FIELD_COLUMNS.slice(:custom_text, :custom_dropdown, :nested_field).values.flatten.each do |f|
      it_behaves_like :additional_data_columns_condition, 'release', 'releases', f
    end
  end
end
