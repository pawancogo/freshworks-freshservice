# spec/controllers/support/employee_onboarding_controller_attachment_spec.rb

require 'spec_helper'

describe Support::EmployeeOnboardingController do
  include TicketHelper
  include Itil::OthersRedis
  include Catalog::ItemHelper
  include Itil::RequesterGroupHelper
  include GroupHelper
  include EmployeeOnboardingHelper
  include APIAuthHelper
  include WorkflowsHelper
  include Cmdb::CmdbTestHelper
  include Itil::AttachmentHelper
  include Helpdesk::AttachmentDownload::Helper

  setup :activate_authlogic

  before_all do
    setup_common_data
  end

  before(:each) do
    log_in(@user)
    @account.clear_onboarding_groups_from_cache
  end

  after(:all) do
    teardown_setup_data
  end

  describe 'Onboarding request setup with attachment field' do
    before_all do
      update_form_group(@account, [@requester_group.id])
      @account.employee_onboarding_form.clear_eob_groups
      @account.reload
    end

    before(:each) do
      @account.make_current
      @account.employee_onboarding_form.update_active(true)
      allow(controller).to receive(:check_owner).and_return(true)
    end

    context 'Basic scenarios' do
      before(:each) do
        @onb_attachment = setup_onboarding_attachment
      end

      it "creates an onboarding request with attachment field" do
        create_onboarding_request
      end

      it "associates attachment with 'OnboardingData' and downloads without issues" do
        create_onboarding_request
        validate_attachment_association
      end
    end

    context 'Bulk import', :sidekiq_testing_disable do
      let(:csv_file_name) { "employee_onboarding.csv" }
      let(:temp_directory) { "./spec/fixtures/files" }
      let(:csv_file_location) { "#{temp_directory}/#{csv_file_name}" }
      let(:csv_file_obj) { ActionDispatch::Http::UploadedFile.new({ filename: csv_file_name, tempfile: File.new(csv_file_location) }) }

      before_all do
        setup_employee_onboarding_import
      end

      it "should generate CSV file for download without attachment fields" do
        download_csv_and_validate
      end

      it "bulk onboarding items in form without mandatory attachment fields" do
        field_mapping = create_csv_file_to_import(csv_file_location)
        import_without_attachment_fields_filled_and_validate(csv_file_name, csv_file_location, csv_file_obj, field_mapping)
      end
    end
  end

  def setup_common_data
    @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
    @requester_group = add_requester_group(@account)
    requester_group_mappings = @requester_group.requester_group_mappings
    @initiator_id = FormService::EmpOnboardingConstants::INITIATOR
    @user = User.find(requester_group_mappings.first.requester_id)

    @account.onboarding_kits.destroy_all
    delete_all_actors_with_forms if @account.employee_onboarding_form.nil?
    create_v2_fields_and_actors_with_attachment

    create_onboarding_kit_fields(@account)
    create_onboarding_kits(@account)
    @account.employee_onboarding_form.update_active(true)

    @tmp_name = "Test Template"
    @parent_template = ob_parent_template || create_onboarding_template({:name => @tmp_name}, true)
    @template = create_onboarding_template({:name => "Child Template"})
  end

  def teardown_setup_data
    @account.reload
    @requester_group.destroy
    @account.onboarding_kits.destroy_all
    @account.employee_onboardings.destroy_all
    @account.onboarding_templates.delete_all
    delete_all_actors_with_forms
  end

  def setup_onboarding_attachment
    build_itil_attachment('UserDraft')
  end

  def create_onboarding_request
    form = @account.employee_onboarding_form.actor_form(@initiator_id)
    form_data = construct_form_data(form.fields)
    post :create, params: { "actor" => @initiator_id, "actor_data_attributes" => form_data.to_json }
    expect(response).to redirect_to support_employee_onboarding_path(@account.employee_onboardings.last)
  end

  def validate_attachment_association
    onboarding_data = @account.employee_onboardings.last.actor_data.first
    associated_attachment = onboarding_data.field_attachments.first
    expect(associated_attachment.id).to eq(@onb_attachment.id)
    expect(associated_attachment.attachable_type).to eq(onboarding_data.class.name)
    expect(can_download?(associated_attachment, {})).to eq(true)
  end

  def download_csv_and_validate
    get :download_csv
    expect(response).to be_successful
    csv_response = response.body
    attachment_fields_names = @account.employee_onboarding_form[:form_data][:fields].select { |_, arr| arr[1] == 1014 }.values.map{|attachment_field| attachment_field.first}
    attachment_fields_names.each do |name|
      expect(csv_response).not_to include(name)
    end
  end

  def setup_employee_onboarding_import
    @account.employee_onboarding_import && @account.employee_onboarding_import.destroy
  end

  def create_csv_file_to_import(csv_file_location)
    @redis_key = Redis::RedisKeys.key(:employee_onboarding_import, @account.id)
    csv_content = []
    form = @account.employee_onboarding_form
    csv_headers = form.actor_form.active_fields_with_section.map(&:name)
    field_mapping = {}
    form_data = create_req_data(form.actor_form.fields)
    csv_row = []
    form_data.merge!({
      "department_name" => @account.departments.first.name, "actor_3" => @agent.email,
      "actor_2" => @agent.email
    })
    csv_headers.each.with_index do |header, index|
      field_mapping[header] = index if form_data.key?(header)
      csv_row << form_data[header]
    end
    csv_content << csv_row
    create_csv_file(csv_file_location, csv_headers, csv_content)
    field_mapping
  end

  def import_without_attachment_fields_filled_and_validate(csv_file_name, csv_file_location, csv_file_obj, field_mapping)
    Sidekiq::Testing.inline! do
      session[:employee_onboarding] = { file_name: csv_file_name, file_path: csv_file_location }
      post :process_file, format: "html", params: { fields: {}, type: "employee_onboarding", file: csv_file_obj }
      set_others_hash_keys(@redis_key,
        [:total, 1, :added, 0, :updated, 0, :failed, 0, :user, @user.id, :import_in_progress,
          true])
      post :bulk_import, format: "html", params: { date_format: "1", type: "employee_onboarding", fields: field_mapping }
    end
    expect(response).to be_successful
  end
end
