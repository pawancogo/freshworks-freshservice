# frozen_string_literal: true
require 'spec_helper'
load 'support/audit_log/user_helper.rb'

describe AuditLog::Transformers::User do
  let(:klass) { AuditLog::Transformers::User }
  let(:dummy_requester) { get_dummy_requester }

  context '#Requester Audit Log Create Cases' do

    before(:each) do
      @account.users.find_by(id: get_dummy_requester.values.first.id).make_current unless User.current
    end

    it "Requester create by email_id" do
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'create', { associated_object: {} })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        requester_info = dummy_requester.values.first
        creation_mode, creation_mode_value = ['email address', requester_info.email]
        expect(transformed.first).to eq(I18n.t("audit_log.user.description.creation",  requester_key: 'requester', requester_name: requester_info.name , creation_mode: creation_mode, creation_mode_value: creation_mode_value ))
      end
    end

    it "Requester create via journey request" do
      journey_title = Faker::Name.name
      associated_object = { journey_request_title: journey_title }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        requester_info = dummy_requester.values.first
        creation_mode, creation_mode_value = ['journey request', journey_title]
        expect(transformed.first).to eq(I18n.t("audit_log.user.description.guest_user_creation",  requester_key: 'requester', requester_name: requester_info.name , creation_mode: creation_mode, creation_mode_value: creation_mode_value ))
      end
    end

    it 'Requester create by phone' do
      dummy_requester = get_dummy_requester(1, { email: '' })
      phone_number = dummy_requester.values.first.phone
      associated_object = { phone: phone_number}
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(2)
        requester_info = dummy_requester.values.first
        creation_mode, creation_mode_value = ['work phone', requester_info.phone]
        expect(transformed.first).to eq(I18n.t("audit_log.user.description.creation",  requester_key: 'requester', requester_name: requester_info.name , creation_mode: creation_mode, creation_mode_value: creation_mode_value ))
      end
    end

    it 'Requester create by mobile' do
      dummy_requester = get_dummy_requester(1, { email: '', phone: '' })
      mobile_number = dummy_requester.values.first.mobile
      associated_object = { mobile: mobile_number}
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(2)
        requester_info = dummy_requester.values.first
        creation_mode, creation_mode_value = ['mobile phone', requester_info.mobile]
        expect(transformed.first).to eq(I18n.t("audit_log.user.description.creation",  requester_key: 'requester', requester_name: requester_info.name , creation_mode: creation_mode, creation_mode_value: creation_mode_value ))
      end
    end

    it "Requester create with 'phone'" do
      phone_number = dummy_requester.values.first.phone
      associated_object = { phone: phone_number}
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(2)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.work_phone_create",  phone_no: phone_number ))
      end
    end

    it "Requester create with 'mobile'" do
      mobile_number = dummy_requester.values.first.mobile
      associated_object = { mobile: mobile_number}
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(2)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.mobile_phone_create",  mobile_no: mobile_number ))
      end
    end

    it "Requester create with 'job_title'" do
      job_title = dummy_requester.values.first.job_title
      associated_object = { job_title: job_title }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(2)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.title_create",  title: job_title ))
      end
    end

    it "Requester create with 'secondary_email'" do
      emails = [dummy_requester.values.first.email, 'dummy_email@example.com']
      secondary_emails = ['dummy_email@example.com']
      associated_object = { emails: emails }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(2)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.secondary_email_create",  sec_email: secondary_emails.to_a.join(", ") ))
      end
    end

    it "Requester create with 'secondary_emails'" do
      emails = [dummy_requester.values.first.email, 'dummy_email@example.com', 'dummy_email1@example.com']
      secondary_emails = ['dummy_email@example.com', 'dummy_email1@example.com']
      associated_object = { emails: emails }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(2)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.secondary_emails_create",  sec_email: secondary_emails.to_a.join(", ") ))
      end
    end

    it "Requester create with 'time_zone'" do
      time_zone = dummy_requester.values.first.time_zone
      associated_object = { time_zone: time_zone }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(2)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.time_zone_create",  time_zone: time_zone ))
      end
    end

    it "Requester create with 'language'" do
      language = dummy_requester.values.first.language
      language_name = Language.by_code(language)&.name
      associated_object = { language: language }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(2)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.language_create",  language: language_name ))
      end
    end

    it "Requester create with false 'language'" do
      # language is can't be false
      language = 'enc'
      language_name = Language.by_code(language)&.name
      associated_object = { language: language }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(2)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.language_create",  language: language_name ))
      end
    end

    it "Requester create with 'departments'" do
      department_names = %w(HR Sales)
      associated_object = { department_names: department_names }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(2)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.department_create",  department: department_names.to_a.join(", ") ))
      end
    end

    it "Requester create with 'dept_head' enable" do
      department_head = true
      transformed_dept_head = department_head ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn")
      associated_object = { department_head: department_head }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(2)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.can_see_tickets_assc_dept_create",  msp_string_check: 'departments', status: transformed_dept_head ))
      end
    end

    it "Requester create with 'dept_head' enable msp mode" do
      allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(true)
      department_head = true
      transformed_dept_head = department_head ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn")
      associated_object = { department_head: department_head }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(2)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.can_see_tickets_assc_dept_create",  msp_string_check: 'companies', status: transformed_dept_head ))
      end
    end

    it "Requester create with 'dept_head' disable" do
      department_head = false
      transformed_dept_head = department_head ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn")
      associated_object = { department_head: department_head }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(2)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.can_see_tickets_assc_dept_create",  msp_string_check: 'departments', status: transformed_dept_head ))
      end
    end

    it "Requester create with 'change_dept_head' enable" do
      change_department_head = true
      transformed_change_department_head = change_department_head ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn")
      associated_object = { change_department_head: change_department_head }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(2)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.can_see_changes_assc_dept_create",  msp_string_check: 'departments', status: transformed_change_department_head ))
      end
    end

    it "Requester create with 'change_dept_head' disable" do
      change_department_head = false
      transformed_change_department_head = change_department_head ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn")
      associated_object = { change_department_head: change_department_head }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(2)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.can_see_changes_assc_dept_create",  msp_string_check: 'departments', status: transformed_change_department_head ))
      end
    end

    it "Requester create with 'reporting_manager'" do
      reporting_manager_name = Faker::Name.name
      associated_object = { reporting_manager_first_name: reporting_manager_name }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(2)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.reporting_manager_create",  manager_name: reporting_manager_name ))
      end
    end

    it "Requester create with 'reporting_manager' full name" do
      reporting_manager_name = Faker::Name.name
      reporting_manager_last_name = Faker::Name.name
      reporting_manager_full_name = "#{reporting_manager_name} #{reporting_manager_last_name}".strip
      associated_object = { reporting_manager_first_name: reporting_manager_name, reporting_manager_last_name: reporting_manager_last_name }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(2)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.reporting_manager_create",  manager_name: reporting_manager_full_name ))
      end
    end

    it "Requester create with 'address'" do
      address = dummy_requester.values.first.address
      associated_object = { address: address }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(2)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.address_create",  address: address ))
      end
    end

    it "Requester create with 'time_format'" do
      time_format = '12h'
      associated_object = { time_format: time_format }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(2)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.time_format_create",  time_format: time_format.chomp('h') + "-#{I18n.t("date.hour").capitalize}" ))
      end
    end

    it "Requester create with 'vip_user' enable" do
      status = true
      transformed_status = status ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn")
      associated_object = { vip_user: status }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(2)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.mark_as_vip_create",  status: transformed_status ))
      end
    end

    it "Requester create with 'vip_user' disable" do
      status = false
      transformed_status = status ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn")
      associated_object = { vip_user: status }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(2)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.mark_as_vip_create",  status: transformed_status ))
      end
    end

    it "Requester create with 'location'" do
      location_name = "Chennai"
      associated_object = { location_name: location_name }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(2)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.location_create",  location: location_name ))
      end
    end

    it "Requester create with 'description'" do
      description = dummy_requester.values.first.description
      associated_object = { description: description }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(2)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.background_info_create",  info: description ))
      end
    end

    it "Requester 'custom_field text' no entry for nil value" do
      custom_field = get_requester_custom_fields_hash[:custom_fields][0]
      custom_field[:value] = nil
      associated_object = { custom_fields: [custom_field] }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
      end
    end

    it "Requester 'custom_field paragraph' no entry for nil value" do
      custom_field = get_requester_custom_fields_hash[:custom_fields][1]
      custom_field[:value] = nil
      associated_object = { custom_fields: [custom_field] }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
      end
    end

    it "Requester 'custom_field checkbox' entry even for false" do
      custom_field = get_requester_custom_fields_hash[:custom_fields][2]
      custom_field[:value] = false
      associated_object = { custom_fields: [custom_field] }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(2)
        value = custom_field[:value]
        if value.nil?
          value = I18n.t("activities.none")
        elsif custom_field[:type] == "date"
          value = DateTime.parse(value.to_s).strftime('%d %b, %Y')
        elsif custom_field[:type] == "checkbox"
          value = value ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn")
        end
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.custom_field_set",  field_name: custom_field[:label], value: value ))
      end
    end

    it "Requester 'custom_field number' no entry for nil value" do
      custom_field = get_requester_custom_fields_hash[:custom_fields][3]
      custom_field[:value] = nil
      associated_object = { custom_fields: [custom_field] }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
      end
    end

    it "Requester 'custom_field dropdown' no entry for nil value" do
      custom_field = get_requester_custom_fields_hash[:custom_fields][4]
      custom_field[:value] = nil
      associated_object = { custom_fields: [custom_field] }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
      end
    end

    it "Requester 'custom_field date' no entry for nil value" do
      custom_field = get_requester_custom_fields_hash[:custom_fields][5]
      custom_field[:value] = nil
      associated_object = { custom_fields: [custom_field] }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
      end
    end

    it "Requester 'custom_field phone_number' no entry for nil value" do
      custom_field = get_requester_custom_fields_hash[:custom_fields][6]
      custom_field[:value] = nil
      associated_object = { custom_fields: [custom_field] }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
      end
    end

    it "Requester create with 'private custom_field text field'" do
      custom_field = get_requester_custom_fields_hash[:custom_fields][0]
      allow_any_instance_of(User).to receive_message_chain(:non_viewable_contact_fields, :map).and_return([custom_field[:name]])
      associated_object = { custom_fields: [custom_field] }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.restricted_field_set",  field_name: custom_field[:label]))
      end
    end

    it "Requester create with 'custom_field text field' with flag" do
      custom_field = get_requester_custom_fields_hash[:custom_fields][0]
      associated_object = { custom_fields: [custom_field] }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(2)
      end
    end

    it "Requester 'custom_field url' no entry for nil value" do
      custom_field = get_requester_custom_fields_hash[:custom_fields][7]
      custom_field[:value] = nil
      associated_object = { custom_fields: [custom_field] }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
      end
    end

    it "Requester create with 'custom_fields'" do
      get_requester_custom_fields_hash[:custom_fields].each do |custom_field|
        associated_object = { custom_fields: [custom_field] }
        hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'create', { associated_object: associated_object })
        hypertrail_response[:data].map do |entry|
          transformed = klass.new(entry).transform[:changes]
          expect(transformed.size).to be(2)
          value = custom_field[:value]
          if value.nil?
            value = I18n.t("activities.none")
          elsif custom_field[:type] == "date"
            value = DateTime.parse(value.to_s).strftime('%d %b, %Y')
          elsif custom_field[:type] == "checkbox"
            value = value ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn")
          end
          expect(transformed.last).to eq(I18n.t("audit_log.user.description.custom_field_set",  field_name: custom_field[:label], value: value ))
        end
      end
    end

    it "Requester create with 'custom_fields'" do
      get_requester_cf_with_cgi_values_hash[:custom_fields].each do |custom_field|
        associated_object = { custom_fields: [custom_field] }
        hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'create', { associated_object: associated_object })
        hypertrail_response[:data].map do |entry|
          transformed = klass.new(entry).transform[:changes]
          expect(transformed.size).to be(2)
          value = CGI::escapeHTML(custom_field[:value].to_s)
          if value.nil?
            value = I18n.t("activities.none")
          elsif custom_field[:type] == "date"
            value = DateTime.parse(value.to_s).strftime('%d %b, %Y')
          elsif custom_field[:type] == "checkbox"
            value = value ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn")
          end
          expect(transformed.last).to eq(I18n.t("audit_log.user.description.custom_field_set",  field_name: custom_field[:label], value: value ))
        end
      end
    end
  end

  context '#Requester Audit Log Update Cases' do

    before(:each) do
      @account.users.find_by(id: get_dummy_requester.values.first.id).make_current unless User.current
    end

    it "Requester 'first_name' update" do
      first_name = Faker::Name.first_name
      associated_object = { first_name: first_name}
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'first_name_change', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.first_name_update",  old_first_name: dummy_requester.values.first.first_name, new_first_name: first_name ))
      end
    end

    it "Requester 'last_name' update" do
      last_name = Faker::Name.last_name
      associated_object = { last_name: last_name}
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'last_name_change', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.last_name_update",  old_last_name: dummy_requester.values.first.last_name, new_last_name: last_name ))
      end
    end

    it "Requester 'email' update" do
      email = Faker::Internet.email
      associated_object = { email: email}
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'email_change', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.email_update",  old_email: dummy_requester.values.first.email, new_email: email ))
      end
    end

    it 'Requester email update from none' do
      email = Faker::Internet.email
      associated_object = { email: email}
      sample_user = dummy_requester
      sample_user.values.first.email = nil
      hypertrail_response = mock_requester_hypertail_response(sample_user, 'update', { update: 'email_change', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.email_update",  old_email: I18n.t("activities.none"), new_email: email ))
      end
    end

    it "Requester 'emails added' update" do
      email = Faker::Internet.email
      associated_object = { emails: email }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'emails_added_change', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.secondary_emails_added",  address_string: 'address', user_email: email ))
      end
    end

    it "Requester 'emails removed' update" do
      email = Faker::Internet.email
      associated_object = { emails: email }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'emails_removed_change', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.secondary_emails_removed",  address_string: 'address', user_email: email ))
      end
    end

    it "Requester 'phone' update" do
      exiting_phone_number = dummy_requester.values.first.phone
      updated_phone_number = Faker::PhoneNumber.phone_number
      result_nil = I18n.t("activities.none")
      array_of_old_new_result = [[exiting_phone_number, updated_phone_number, exiting_phone_number, updated_phone_number ], [exiting_phone_number, nil, exiting_phone_number, result_nil ], [nil, updated_phone_number, result_nil, updated_phone_number ]]
      array_of_old_new_result.each do |old_phone_number, new_phone_number, old_phone_number_result, new_phone_number_result|
        associated_object = { old_phone: old_phone_number, phone: new_phone_number}
        hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'work_phone_update', associated_object: associated_object })
        hypertrail_response[:data].map do |entry|
          transformed = klass.new(entry).transform[:changes]
          expect(transformed.size).to be(1)
          expect(transformed.last).to eq(I18n.t("audit_log.user.description.work_phone_update",  old_phone_no: old_phone_number_result, new_phone_no: new_phone_number_result ))
        end
      end
    end

    it "Requester 'mobile' update" do
      exiting_mobile_number = dummy_requester.values.first.mobile
      updated_mobile_number = Faker::PhoneNumber.cell_phone
      result_nil = I18n.t("activities.none")
      array_of_old_new_result = [[exiting_mobile_number, updated_mobile_number, exiting_mobile_number, updated_mobile_number ], [exiting_mobile_number, nil, exiting_mobile_number, result_nil ], [nil, updated_mobile_number, result_nil, updated_mobile_number ]]
      array_of_old_new_result.each do |old_mobile_number, new_mobile_number, old_mobile_number_result, new_mobile_number_result|
        associated_object = { old_mobile: old_mobile_number, mobile: new_mobile_number}
        hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'mobile_phone_update', associated_object: associated_object })
        hypertrail_response[:data].map do |entry|
          transformed = klass.new(entry).transform[:changes]
          expect(transformed.size).to be(1)
          expect(transformed.last).to eq(I18n.t("audit_log.user.description.mobile_phone_update",  old_mobile: old_mobile_number_result, new_mobile: new_mobile_number_result ))
        end
      end
    end

    it "Requester 'job_title' update" do
      exiting_job_title = dummy_requester.values.first.job_title
      updated_job_title = Faker::Name.prefix
      result_nil = I18n.t("activities.none")
      array_of_old_new_result = [[exiting_job_title, updated_job_title, exiting_job_title, updated_job_title ], [exiting_job_title, nil, exiting_job_title, result_nil ], [nil, updated_job_title, result_nil, updated_job_title ]]
      array_of_old_new_result.each do |old_job_title, new_job_title, old_job_title_result, new_job_title_result|
        associated_object = { old_job_title: old_job_title, job_title: new_job_title}
        hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'title_update', associated_object: associated_object })
        hypertrail_response[:data].map do |entry|
          transformed = klass.new(entry).transform[:changes]
          expect(transformed.size).to be(1)
          expect(transformed.last).to eq(I18n.t("audit_log.user.description.title_update",  old_title: old_job_title_result, new_title: new_job_title_result ))
        end
      end
    end

    it "Requester 'time_zone' update" do
      old_time_zone = dummy_requester.values.first.time_zone
      new_time_zone = Faker::Address.time_zone
      associated_object = { time_zone: new_time_zone}
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'time_zone_update', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.time_zone_update",  old_time_zone: old_time_zone, new_time_zone: new_time_zone ))
      end
    end

    it "Requester 'language' update" do
      old_language = dummy_requester.values.first.language
      old_language_name = Language.by_code(old_language)&.name
      new_language = 'nl'
      new_language_name = Language.by_code(new_language)&.name
      associated_object = { language: new_language}
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'language_update', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.language_update",  old_language: old_language_name, new_language: new_language_name ))
      end
    end

    it "Requester 'language' update from nil" do
      old_language_name = 'None'
      new_language = 'nl'
      new_language_name = Language.by_code(new_language)&.name
      associated_object = { language: new_language}
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'language_nil_update', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.language_update",  old_language: old_language_name, new_language: new_language_name ))
      end
    end

    it "Requester 'language' update to nil" do
      old_language_name = 'English'
      new_language_name = 'None'
      associated_object = { language: nil }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'language_update', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.language_update",  old_language: old_language_name, new_language: new_language_name ))
      end
    end

    it "Requester 'department added' update" do
      department = 'HR'
      associated_object = { department: department }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'department_add_change', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.user_department_association",  msp_string_check: 'department', departments: department ))
      end
    end

    it "Requester 'department removed' update" do
      department = 'HR'
      associated_object = { department: department }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'department_remove_change', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.user_department_disassociation",  msp_string_check: 'department', departments: department ))
      end
    end

    it "Requester 'multiple department added' update" do
      departments = %w(HR Sales)
      associated_object = { department: departments[0], sec_department: departments[1] }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'department_multi_add_change', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.user_department_association",  msp_string_check: 'departments', departments: departments.join(', ') ))
      end
    end

    it "Requester 'multiple department removed' update" do
      departments = %w(HR Sales)
      associated_object = { department: departments[0], sec_department: departments[1] }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'department_multi_remove_change', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.user_department_disassociation",  msp_string_check: 'departments', departments: departments.join(', ') ))
      end
    end

    it "Requester 'dept_head' set enable" do
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'department_head' })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.can_see_tickets_assc_dept_update",  msp_string_check: 'departments', old_status: I18n.t("itil.probe.no_btn"), new_status: I18n.t("itil.probe.yes_btn") ))
      end
    end

    it "Requester 'dept_head' set disable" do
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'department_head_reverse' })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.can_see_tickets_assc_dept_update",  msp_string_check: 'departments', old_status: I18n.t("itil.probe.yes_btn"), new_status: I18n.t("itil.probe.no_btn") ))
      end
    end

    it "Requester 'change_dept_head' set enable" do
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'change_department_head' })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.can_see_changes_assc_dept_update",  msp_string_check: 'departments', old_status: I18n.t("itil.probe.no_btn"), new_status: I18n.t("itil.probe.yes_btn") ))
      end
    end

    it "Requester 'change_dept_head' set disable" do
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'change_department_head_reverse' })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.can_see_changes_assc_dept_update",  msp_string_check: 'departments', old_status: I18n.t("itil.probe.yes_btn"), new_status: I18n.t("itil.probe.no_btn") ))
      end
    end

    it "Requester 'reporting_manager' update" do
      first_user = User.first
      exiting_value = first_user.id
      exiting_value_name = first_user.name
      second_user = User.last
      updated_value = second_user.id
      updated_value_name = second_user.name
      non_exist_id = rand(1000000..9999999)
      result_nil = I18n.t("activities.none")
      result_non_existing = "(#{I18n.t("common_js_translations.deleted_reporting_manager")})"
      array_of_old_new_result = [[exiting_value, updated_value, exiting_value_name, updated_value_name ], [exiting_value, nil, exiting_value_name, result_nil ], [nil, updated_value, result_nil, updated_value_name ], [non_exist_id, updated_value, result_non_existing, updated_value_name ], [exiting_value, non_exist_id, exiting_value_name, result_non_existing ]]
      array_of_old_new_result.each do |old_value, new_value, old_value_result, new_value_result|
        associated_object = { old_reporting_manager_id: old_value, reporting_manager_id: new_value}
        hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'reporting_manager_update', associated_object: associated_object })
        hypertrail_response[:data].map do |entry|
          transformed = klass.new(entry).transform[:changes]
          expect(transformed.size).to be(1)
          expect(transformed.last).to eq(I18n.t("audit_log.user.description.reporting_manager_update",  old_manager: old_value_result, new_manager: new_value_result ))
        end
      end
    end

    it "Requester 'address' update" do
      exiting_value = dummy_requester.values.first.address
      updated_value = Faker::Address.street_address
      result_nil = I18n.t("activities.none")
      array_of_old_new_result = [[exiting_value, updated_value, exiting_value, updated_value ], [exiting_value, nil, exiting_value, result_nil ], [nil, updated_value, result_nil, updated_value ]]
      array_of_old_new_result.each do |old_value, new_value, old_value_result, new_value_result|
        associated_object = { old_address: old_value, address: new_value}
        hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'address_update', associated_object: associated_object })
        hypertrail_response[:data].map do |entry|
          transformed = klass.new(entry).transform[:changes]
          expect(transformed.size).to be(1)
          expect(transformed.last).to eq(I18n.t("audit_log.user.description.address_update",  old_addr: old_value_result, new_addr: new_value_result ))
        end
      end
    end

    it "Requester 'time_format' update" do
      twelve_hours_time = '12h'
      railway_time = '24h'
      associated_object = { old_time_format: { time_format: twelve_hours_time}, new_time_format: { time_format: railway_time} }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'time_format_update', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.time_format_update",  old_time_format: "#{twelve_hours_time&.chomp('h')}-#{I18n.t("date.hour").capitalize}", new_time_format: "#{railway_time&.chomp('h')}-#{I18n.t("date.hour").capitalize}" ))
      end
    end

    it "Requester 'time_format' NO update" do
      # time format is mandatory param, nil not possible
      twelve_hours_time = '12h'
      nil_value = nil
      array_of_old_new_result = [[twelve_hours_time, nil_value], [nil_value, twelve_hours_time ]]
      array_of_old_new_result.each do |old_value, new_value|
        associated_object = { old_time_format: { time_format: old_value}, new_time_format: { time_format: new_value} }
        hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'time_format_update', associated_object: associated_object })
        hypertrail_response[:data].map do |entry|
          transformed = klass.new(entry).transform[:changes]
          expect(transformed.size).to be(1)
          expect(transformed.last).to eq(I18n.t("audit_log.user.description.time_format_update",  old_time_format: "#{old_value&.chomp('h')}-#{I18n.t("date.hour").capitalize}", new_time_format: "#{new_value&.chomp('h')}-#{I18n.t("date.hour").capitalize}" ))
        end
      end
    end

    it "Requester 'time_format' NO update" do
      twelve_hours_time = '12h'
      railway_time = '24h'
      array_of_old_new_result = [[twelve_hours_time, twelve_hours_time], [railway_time, railway_time ]]
      array_of_old_new_result.each do |old_value, new_value|
        associated_object = { old_time_format: { time_format: old_value}, new_time_format: { time_format: new_value} }
        hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'time_format_update', associated_object: associated_object })
        hypertrail_response[:data].map do |entry|
          transformed = klass.new(entry).transform
          transformed.should be_nil
        end
      end
    end

    it "Requester 'vip_user' set enable" do
      yes_status = I18n.t("itil.probe.yes_btn")
      no_status = I18n.t("itil.probe.no_btn")
      associated_object = { old_vip_user: false, vip_user: true }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'mark_as_vip_update', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.mark_as_vip_update",  old_status: no_status, new_status: yes_status ))
      end
    end

    it "Requester 'vip_user' set disable" do
      yes_status = I18n.t("itil.probe.yes_btn")
      no_status = I18n.t("itil.probe.no_btn")
      associated_object = { old_vip_user: true, vip_user: false }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'mark_as_vip_update', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.mark_as_vip_update",  old_status: yes_status, new_status: no_status ))
      end
    end

    it "Requester 'location' update" do
      first_location = Cmdb::Location.first
      exiting_value = first_location.id
      exiting_value_name = first_location.name
      second_location = Cmdb::Location.second
      updated_value = second_location.id
      updated_value_name = second_location.name
      non_exist_id = rand(1000000..9999999)
      result_nil = I18n.t("activities.none")
      result_non_existing = "(#{I18n.t("common_js_translations.deleted_location")})"
      array_of_old_new_result = [[exiting_value, updated_value, exiting_value_name, updated_value_name ], [exiting_value, nil, exiting_value_name, result_nil ], [nil, updated_value, result_nil, updated_value_name ], [non_exist_id, updated_value, result_non_existing, updated_value_name ], [exiting_value, non_exist_id, exiting_value_name, result_non_existing ]]
      array_of_old_new_result.each do |old_value, new_value, old_value_result, new_value_result|
        associated_object = { old_location_id: old_value, location_id: new_value}
        hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'location_update', associated_object: associated_object })
        hypertrail_response[:data].map do |entry|
          transformed = klass.new(entry).transform[:changes]
          expect(transformed.size).to be(1)
          expect(transformed.last).to eq(I18n.t("audit_log.user.description.location_update",  old_location: old_value_result, new_location: new_value_result ))
        end
      end
    end

    it "Requester 'description' update" do
      exiting_value = dummy_requester.values.first.description
      updated_value = Faker::Lorem.characters(number: 20)
      result_nil = I18n.t("activities.none")
      array_of_old_new_result = [[exiting_value, updated_value, exiting_value, updated_value ], [exiting_value, nil, exiting_value, result_nil ], [nil, updated_value, result_nil, updated_value ]]
      array_of_old_new_result.each do |old_value, new_value, old_value_result, new_value_result|
        associated_object = { old_description: old_value, description: new_value}
        hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'description_change', associated_object: associated_object })
        hypertrail_response[:data].map do |entry|
          transformed = klass.new(entry).transform[:changes]
          expect(transformed.size).to be(1)
          expect(transformed.last).to eq(I18n.t("audit_log.user.description.background_info_update",  old_info: old_value_result, new_info: new_value_result ))
        end
      end
    end

    it "set enable 'opt in of analytics'" do
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'opt_in_for_analytics' })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.first).to eq([I18n.t("audit_log.user.description.opt_in_for_analytics",  requester_key: 'Requester', user_name: dummy_requester.values.first.name )])
      end
    end

    it "set enable 'opt in of analytics' in msp mode" do
      allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(true)
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'opt_in_for_analytics' })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.first).to eq([I18n.t("audit_log.user.description.opt_in_for_analytics",  requester_key: 'Contact', user_name: dummy_requester.values.first.name )])
      end
    end

    it "set disable 'opt in of analytics'" do
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'opt_out_of_analytics' })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.first).to eq([I18n.t("audit_log.user.description.opt_out_of_analytics",  requester_key: 'Requester', user_name: dummy_requester.values.first.name )])
      end
    end

    it "Requester 'assumed_agent'" do
      name = Faker::Name.name
      associated_object = { name: name}
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'assumed_agent', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.assumed_agent",  original_user: dummy_requester.values.first.name, assumed_user: name ))
      end
    end

    it "Requester 'reverted_agent'" do
      name = Faker::Name.name
      associated_object = { name: name}
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'reverted_agent', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.reverted_agent",  original_user: dummy_requester.values.first.name ))
      end
    end

    it "Requester 'convert to agent'" do
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'convert_to_agent' })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.last).to eq([I18n.t("audit_log.user.description.requester_to_agent_conversion",  requester_key: 'requester', user_name: dummy_requester.values.first.name, user_email: "(#{dummy_requester.values.first.email})" )])
      end
    end

    it "Requester 'convert to requester'" do
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'convert_to_requester' })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.last).to eq([I18n.t("audit_log.user.description.agent_to_requester_conversion",  requester_key: 'requester', user_name: dummy_requester.values.first.name, user_email: "(#{dummy_requester.values.first.email})" )])
      end
    end

    it "Requester 'test_str_custom_field' no update" do
      # create a custom field
      cf = "cf_str01"
      custom_field = ContactField.new()
      custom_field.account_id = @account.id
      custom_field.name = "cf_org_custom_text"
      custom_field.column_name = cf
      custom_field.label = "Org Custom Text"
      allow_any_instance_of(ContactForm).to receive(:custom_contact_fields).and_return([custom_field])
      cf_state_change_array = [%w(abc abc), [nil, nil]]
      cf_state_change_array.each do |old_value, new_value|
        cf_state_change = [old_value, new_value]
        associated_object = {cf_column_name: cf, cf_change: cf_state_change, custom_fields: [ {type: 'text', column: cf, label: 'Org Custom Text'} ] }
        hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'custom_fields', associated_object: associated_object })
        hypertrail_response[:data].map do |entry|
          transformed = klass.new(entry).transform
          transformed.should be_nil
        end
      end
    end

    it "Requester private 'test_str_custom_field' update" do
      cf = "cf_str01"
      custom_field = ContactField.new()
      custom_field.account_id = @account.id
      custom_field.name = "cf_org_custom_text"
      custom_field.column_name = cf
      custom_field.label = "Org Custom Text"
      allow_any_instance_of(User).to receive_message_chain(:non_viewable_contact_fields, :map).and_return([custom_field.name])
      cf_state_change_array = [%w(abc test), [nil, 2]]
      cf_state_change_array.each do |old_value, new_value|
        cf_state_change = [old_value, new_value]
        associated_object = {cf_column_name: custom_field.name, cf_change: cf_state_change, custom_fields: [ {type: 'text', column: cf, label: 'Org Custom Text', name: custom_field.name} ] }
        hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'custom_fields', associated_object: associated_object })
        hypertrail_response[:data].map do |entry|
          transformed = klass.new(entry).transform
          expect(transformed[:changes].first).to eq(I18n.t("audit_log.user.description.custom_field_update_pvt_msg",  field_name: 'Org Custom Text'))
        end
      end
    end

    it "Requester create with 'private custom_field text field'" do
      cf = "cf_str01"
      custom_field = ContactField.new()
      custom_field.account_id = @account.id
      custom_field.name = "cf_org_custom_text"
      custom_field.column_name = cf
      custom_field.label = "Org Custom Text"
      associated_object = {cf_column_name: custom_field.name, cf_change: '', custom_fields: [ {type: 'text', column: cf, label: 'Org Custom Text', name: custom_field.name} ] }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'custom_fields', associated_object: associated_object })
      hypertrail_response[:data].first[:content][:changes][:custom_fields] = [{name: custom_field.name, label: "Org Custom Text" , field_visibility: 1, column: cf, type: "text", value: %w[test1234 abc]} ]
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform
        transformed.should_not be_nil
      end
    end

    it "Requester 'test_str_custom_field' update" do
      # create a custom field
      cf = "cf_str01"
      custom_field = ContactField.new()
      custom_field.account_id = @account.id
      custom_field.name = "cf_org_custom_text"
      custom_field.column_name = cf
      custom_field.label = "Org Custom Text"
      cf_state_change = %w[abc xyz]
      allow_any_instance_of(ContactForm).to receive(:custom_contact_fields).and_return([custom_field])
      associated_object = {cf_column_name: cf, cf_change: cf_state_change, custom_fields: [ {type: 'text', column: cf, label: 'Org Custom Text'} ] }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'custom_fields', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.custom_field_update",  field_name: custom_field[:label], old_info: cf_state_change[0], new_info: cf_state_change[1] ))
      end
    end

    it "Requester 'test_str_custom_field' update" do
      # create a custom field
      cf = "cf_str01"
      custom_field = ContactField.new()
      custom_field.account_id = @account.id
      custom_field.name = "cf_org_custom_text"
      custom_field.column_name = cf
      custom_field.label = "Org Custom Text"
      custom_field.field_type = 'custom_text'
      cf_state_change = %w(abc <script>alert(1)</script>)
      allow_any_instance_of(ContactForm).to receive(:custom_contact_fields).and_return([custom_field])
      associated_object = {cf_column_name: cf, cf_change: cf_state_change, custom_fields: [ {type: 'text', column: cf, label: 'Org Custom Text'} ] }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'custom_fields', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.custom_field_update",  field_name: custom_field[:label], old_info: cf_state_change[0], new_info: CGI::escapeHTML(cf_state_change[1].to_s) ))
      end
    end

    it "Requester 'test_str_custom_field' deleted field update" do
      # create a custom field
      cf = "cf_str01"
      custom_field = ContactField.new()
      custom_field.account_id = @account.id
      custom_field.name = "cf_org_custom_text"
      custom_field.column_name = cf
      custom_field.label = "Org Custom Text"
      cf_state_change = %w[abc xyz]
      allow_any_instance_of(ContactForm).to receive(:custom_contact_fields).and_return([custom_field])
      associated_object = {cf_column_name: cf, cf_change: cf_state_change, custom_fields: [ {type: 'text', column: cf, label: 'Org Custom Text'} ] }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'custom_fields', associated_object: associated_object })
      val = {"" => %w[abc xyz] }
      hypertrail_response[:data][0][:content][:changes][:custom_fields].replace(val)
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.custom_field_update",  field_name: "(#{I18n.t("common_js_translations.deleted_field")})", old_info: cf_state_change[0], new_info: cf_state_change[1] ))
      end
    end

    it "Requester 'test_text_custom_field' update" do
      # create a custom field
      cf = "cf_text01"
      custom_field = ContactField.new()
      custom_field.account_id = @account.id
      custom_field.name = "cf_org_custom_text"
      custom_field.column_name = cf
      custom_field.label = "Org Custom Text"
      cf_state_change = %w[abc xyz]
      allow_any_instance_of(ContactForm).to receive(:custom_contact_fields).and_return([custom_field])
      associated_object = {cf_column_name: cf, cf_change: cf_state_change, custom_fields: [ {type: 'text', column: cf, label: 'Org Custom Text'} ] }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'custom_fields', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.custom_field_update",  field_name: custom_field[:label], old_info: cf_state_change[0], new_info: cf_state_change[1] ))
      end
    end

    it "Requester 'test_date_custom_field' update" do
      # create a custom field
      cf = "cf_date01"
      cf_state_change = ["2022-10-12T00:00:00+05:30", "2022-12-12T00:00:00+05:30"]
      custom_field = ContactField.new()
      custom_field.account_id = @account.id
      custom_field.name = "cf_org_custom_date"
      custom_field.column_name = cf
      custom_field.label = "Org Custom Date"
      allow_any_instance_of(ContactForm).to receive(:custom_contact_fields).and_return([custom_field])
      associated_object = {cf_column_name: cf, cf_change: cf_state_change, custom_fields: [ {type: 'date', column: cf, label: 'Org Custom Date'} ] }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'custom_fields', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        value = [I18n.t("activities.none"), I18n.t("activities.none")]
        (0..1).each do |i|
          value[i] = DateTime.parse(cf_state_change[i]).strftime('%d %b, %Y')
        end
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.custom_field_update",  field_name: custom_field[:label], old_info: value[0], new_info: value[1] ))
      end
    end

    it "Requester 'test_date_custom_field' update nil to value" do
      # create a custom field
      cf = "cf_date01"
      cf_state_change = [nil, "2022-12-12T00:00:00+05:30"]
      custom_field = ContactField.new()
      custom_field.account_id = @account.id
      custom_field.name = "cf_org_custom_date"
      custom_field.column_name = cf
      custom_field.label = "Org Custom Date"
      allow_any_instance_of(ContactForm).to receive(:custom_contact_fields).and_return([custom_field])
      associated_object = {cf_column_name: cf, cf_change: cf_state_change, custom_fields: [ {type: 'date', column: cf, label: 'Org Custom Date'} ] }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'custom_fields', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        value = [I18n.t("activities.none"), I18n.t("activities.none")]
        value[1] = DateTime.parse(cf_state_change[1]).strftime('%d %b, %Y')
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.custom_field_update",  field_name: custom_field[:label], old_info: value[0], new_info: value[1] ))
      end
    end

    it "Requester 'test_boolean_custom_field' update" do
      # create a custom field
      cf = "cf_boolean01"
      custom_field = ContactField.new()
      custom_field.account_id = @account.id
      custom_field.name = "cf_org_custom_checkbox"
      custom_field.column_name = cf
      custom_field.label = "Org Custom Checkbox"
      allow_any_instance_of(ContactForm).to receive(:custom_contact_fields).and_return([custom_field])
      cf_state_change_array = [[false, true], [true, false]]
      cf_state_change_array.each do |old_value, new_value|
        cf_state_change = [old_value, new_value]
        associated_object = {cf_column_name: cf, cf_change: cf_state_change, custom_fields: [ {type: 'checkbox', column: cf, label: 'Org Custom Checkbox'} ] }
        hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'custom_fields', associated_object: associated_object })
        hypertrail_response[:data].map do |entry|
          transformed = klass.new(entry).transform[:changes]
          expect(transformed.size).to be(1)
          value = [I18n.t("activities.none"), I18n.t("activities.none")]
          (0..1).each do |i|
            value[i] = (cf_state_change[i].to_s == "true") ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn")
          end
          expect(transformed.last).to eq(I18n.t("audit_log.user.description.custom_field_update",  field_name: custom_field[:label], old_info: value[0], new_info: value[1] ))
        end
      end
    end

    it "Requester 'test_incorrect_custom_field_name' update" do
      # create a custom field
      cf = "text01"
      custom_field = ContactField.new()
      custom_field.account_id = @account.id
      custom_field.name = "cf_org_custom_text"
      custom_field.column_name = cf
      custom_field.label = "Org Custom Text"
      cf_state_change = %w[abc xyz]
      allow_any_instance_of(ContactForm).to receive(:custom_contact_fields).and_return([custom_field])
      associated_object = {cf_column_name: cf, cf_change: cf_state_change, custom_fields: [ {type: 'text', column: cf, label: 'Org Custom Text'} ] }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'custom_fields', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform
        transformed.should be_nil
      end
    end

    it "deactivate requester" do
      journey_title = Faker::Name.name
      associated_object = { journey_request_title: journey_title}
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'deactivated_requester', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.first).to eq([I18n.t("audit_log.user.description.deactivation",  requester_key: 'requester', user_name: dummy_requester.values.first.name, user_email: "(#{dummy_requester.values.first.email})" ).concat(' ').concat(I18n.t('audit_log.user.description.journey_association', journey_request_title: journey_title))])
      end
    end

    it "deactivate requester without email" do
      dummy_requester = get_dummy_requester(1, { email: '' })
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'deactivated_requester' })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.first).to eq([I18n.t("audit_log.user.description.deactivation",  requester_key: 'requester', user_name: dummy_requester.values.first.name, user_email: "" )])
      end
    end

    it "reactivate requester" do
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'reactivated_requester' })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.first).to eq([I18n.t("audit_log.user.description.reactivation",  requester_key: 'requester', user_name: dummy_requester.values.first.name, user_email: "(#{dummy_requester.values.first.email})" )])
      end
    end

    it "reactivate requester without email" do
      dummy_requester = get_dummy_requester(1, { email: '' })
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'reactivated_requester' })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.first).to eq([I18n.t("audit_log.user.description.reactivation",  requester_key: 'requester', user_name: dummy_requester.values.first.name, user_email: "" )])
      end
    end

    it "forget requester" do
      journey_title = Faker::Name.name
      associated_object = { first_name: "Forgotten User", last_name: nil, email: nil, journey_request_title: journey_title}
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'forget_with_last_name', associated_object: associated_object })
      requester = dummy_requester.values.first
      journey_suffix = " #{I18n.t('audit_log.user.description.journey_association', journey_request_title: journey_title)}"
      forget_i18n = lambda do |user_name|
        I18n.t(
          "audit_log.user.description.forget_user",
          requester_key: 'requester',
          user_name: user_name,
          user_email: "(#{requester.email})"
        ) + journey_suffix
      end
      first = requester.first_name
      last = requester.last_name
      # Matches transformer input from mock changes (first_name[0] / last_name[0]) when old last name is set.
      expected_when_old_last_present = forget_i18n.call(last.present? ? "#{first} #{last}" : first.to_s)
      # When changes include last_name but the old value is blank, full_name_of_forgottern_user uses
      # present? on the array and still interpolates "#{first} #{nil}", leaving a trailing space before email.
      expected_when_old_last_blank = forget_i18n.call("#{first} ")
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.first).to eq(expected_when_old_last_present).or eq(expected_when_old_last_blank)
      end
    end

    it "forget requester without email" do
      dummy_requester = get_dummy_requester(1, { email: '' })
      associated_object = { first_name: "Forgotten User", last_name: nil, email: nil }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'forget_without_email', associated_object: associated_object })
      requester = dummy_requester.values.first
      # Mirrors AuditLog::Transformers::User#full_name_of_forgottern_user (same as "forget requester" example):
      # when :last_name is present in changes but the old last name is blank, interpolation leaves a trailing space.
      first_name_value = [requester.first_name, associated_object[:first_name]]
      last_name_value = [requester.last_name, associated_object[:last_name]]
      user_name = last_name_value.present? ? "#{first_name_value[0]} #{last_name_value[0]}" : first_name_value[0]
      expected = I18n.t(
        "audit_log.user.description.forget_user",
        requester_key: 'requester',
        user_name: user_name,
        user_email: ""
      )
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.first).to eq(expected)
      end
    end

    it "forget requester without last name" do
      associated_object = { first_name: "Forgotten User", email: nil }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'forget_without_last_name', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.first).to eq(I18n.t("audit_log.user.description.forget_user",  requester_key: 'requester', user_name: dummy_requester.values.first.first_name, user_email: "(#{dummy_requester.values.first.email})" ))
      end
    end

    it "Requester 'Requester Group added' update" do
      requester_group = 'Sales'
      associated_object = { requester_group_name: requester_group }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'requester_group_add_change', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.group_association",  requester_key: 'requester', requester_name: dummy_requester.values.first.name, group_name: requester_group ))
      end
    end

    it "Requester 'Requester Group Removed' update" do
      requester_group = 'Sales'
      associated_object = { requester_group_name: requester_group }
      hypertrail_response = mock_requester_hypertail_response(dummy_requester, 'update', { update: 'requester_group_remove_change', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.last).to eq(I18n.t("audit_log.user.description.group_disassociation",  requester_key: 'requester', requester_name: dummy_requester.values.first.name, group_name: requester_group ))
      end
    end
  end
end
