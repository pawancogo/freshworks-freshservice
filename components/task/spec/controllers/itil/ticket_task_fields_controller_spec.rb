require_relative '../../spec_helper'

require_relative(Rails.root.join("spec/support/workspaces_helper.rb"))
require_relative(Rails.root.join('components/itil/spec/helpers/itil/workspace_helper.rb'))
require_relative(Rails.root.join('components/itil/spec/helpers/itil/workspace_form_fields_helper.rb'))
require_relative(Rails.root.join('components/itil/spec/helpers/itil/workspace_helper.rb'))
module Itil
  RSpec.describe TicketTaskFieldsController, type: :controller, v2_controller: true do
    routes { Task::Engine.routes }
    include(::FormFieldTestHelper)
    include(::WorkspacesHelper)
    include(::Itil::WorkspaceHelper)
    include(::Itil::WorkspaceFormFieldsHelper)
    before do
      setup
      @account = Account.current
      @account.reload
      ticket_task_form_setup
    end

    after do
      delete_custom_fields
    end

    def field_class
      Itil::ItTaskFormField
    end
    def mod
      :ticket
    end
    def field_class_name
      :ticket_task_field
    end
    def ticket_task_form_setup
      form.destroy if form
      it_task_form = @account.send("build_#{mod}_task_form", :name => "#{mod.to_s.titleize} Task Form".freeze, :fields => FormService::ItTaskFields.get_default_fields)
      it_task_form.save!
    end
    it("index ticket task default fields") do
      get(:index, controller_params)
      assert_response(200)
      response = JSON.parse(@response.body)
      expect(FormService::ItTaskFields.get_default_fields.select { |x| x[:visible] != false }.map { |x| x[:name] }).to(eq(response[root_key].map { |x| x['name'] }))
    end
    it("index ticket task fields with only manage tickets permission") do
      begin
        (stub_private_api
        role = create_role(:name => Faker::Name.name, :privilege_list => (["manage_tickets"]))
        role_arr = [{ :role_id => role.id, :scope => User::SCOPE_MAPPING_BY_TOKEN["assigned_items"] }]
        restricted_agent = add_agent(@account, :name => Faker::Name.name, :active => 1, :user_roles_attributes => role_arr)
        restricted_agent.make_current
        get(:index, controller_params)
        assert_response(200))
      ensure
        stub_public_api
      end
    end

    it 'should return field_count left for each fields' do
      stub_private_api
      create_custom_field(:text)
      get(:index, controller_params)
      assert_response(200)
      response = JSON.parse(@response.body)
      actual_keys = response['meta']['field_limit_by_type'].keys
      %w(custom_text custom_phone_number custom_dropdown custom_number custom_checkbox custom_paragraph custom_url custom_decimal custom_date custom_big_number custom_rich_text).each do |key|
        expect(actual_keys).to include(key)
      end
      expect(actual_keys).to include('custom_attachment') if Account.current.itsm_task_new_field_types?
    end

    it("update ticket task default fields") do
      all_fields = task_fields
      all_fields.detect { |x| (x[:name] == "description") }.merge!(:field_options => ({ :required_for_create => true, :required_for_closure => false }))
      put(:update, construct_params(:ticket_task_field => all_fields.to_json))
      assert_response(200)
      updated_response = JSON.parse(@response.body)
      updated_field = updated_response[root_key].detect { |x| (x["name"] == "description") }
      expect("true").to(eq(updated_field["field_options"]["required_for_create"]))
    end

    it 'sanitizes label and placeholder in sanitize_params' do
      all_fields = task_fields
      custom_field = all_fields.detect { |x| x[:name] == 'title' }
      custom_field[:label] = '<script>alert(1)</script>Safe'
      custom_field[:placeholder] = '<b>Placeholder</b>'
      put(:update, construct_params(ticket_task_field: all_fields.to_json))
      assert_response(200)
      updated_response = JSON.parse(@response.body)
      updated_field = updated_response[root_key].detect { |x| x['name'] == 'title' }
      expect(updated_field['label']).not_to include('<script>')
      expect(updated_field['placeholder']).not_to include('<b>')
    end

    # Coverage: validate_params early return + sanitize_params early return (lines 17, 26)
    it 'validate_params and sanitize_params return early when params[cname] is blank' do
      controller.params[controller.send(:cname)] = nil
      expect(controller.send(:validate_params)).to be_nil
      controller.params[controller.send(:cname)] = ''
      expect(controller.send(:sanitize_params)).to be_nil
    end

    # Coverage: sanitize_params line 29 — fields.blank? branch
    it 'sanitize_params returns early when parsed fields are empty' do
      controller.params[controller.send(:cname)] = '[]'
      expect(controller.send(:sanitize_params)).to be_nil
    end

    # Coverage: validate_params renders errors when validation fails
    it 'validate_params renders errors when validation fails' do
      all_fields = task_fields
      invalid_field = { label: 'Bad', type: 9999, field_options: {}, action: 'create' }
      all_fields << invalid_field
      put(:update, construct_params(ticket_task_field: all_fields.to_json))
      assert_response(400)
      json = JSON.parse(@response.body)
      expect(json['message']['error_msg']).to be_present
    end

    # Coverage: sanitize_formula_field_expressions (via Utils) + sanitize_field_by_type (concern lines 69-75)
    it 'sanitize_field_by_type strips HTML from help_text and sanitize_formula_field_expressions converts double quotes in expr' do
      fields = [
        { 'label' => 'SanitizeMe', 'type' => 1001,
          'field_options' => { 'formula' => 'true', 'expr' => 'concat("a","b")', 'help_text' => '<b>help</b>' },
          'custom' => true }
      ]
      controller.send(:sanitize_formula_field_expressions, fields)
      fields.each { |f| controller.send(:sanitize_field_by_type, f) }
      formula = fields.first
      expect(formula.dig('field_options', 'expr')).to eq("concat('a','b')")
      expect(formula.dig('field_options', 'help_text')).not_to include('<b>')
    end

    it 'sanitize_formula_field_expressions returns early for blank fields' do
      expect(controller.send(:sanitize_formula_field_expressions, nil)).to be_nil
      expect(controller.send(:sanitize_formula_field_expressions, [])).to be_nil
    end

    # Coverage: sanitize_field_by_type strips expression_details (concern lines 71, 72)
    it 'sanitize_field_by_type strips expression_details from formula field_options' do
      field = { 'label' => 'StripED', 'type' => 1001,
        'field_options' => {
          'formula' => 'true', 'expr' => "concat('a','b')",
          'expression_details' => { 'ui_expr' => "concat('a','b')", 'form_fields' => ['title'] },
          :expression_details => { 'ui_expr' => "concat('a','b')" }
        },
        'custom' => true }
      controller.send(:sanitize_field_by_type, field)
      expect(field.dig('field_options', 'expression_details')).to be_nil
      expect(field.dig('field_options', :expression_details)).to be_nil
    end

    # Coverage: sanitize_field_by_type when expression_details is absent (concern lines 71, 72)
    it 'sanitize_field_by_type completes without error when expression_details keys are absent' do
      field = { 'label' => 'NoED', 'type' => 1001,
        'field_options' => { 'formula' => 'true', 'expr' => '1+1' },
        'custom' => true }
      expect { controller.send(:sanitize_field_by_type, field) }.not_to raise_error
      expect(field['field_options']).not_to have_key('expression_details')
    end

    # Coverage: sanitize_field_by_type attachment branch (concern lines 73, 74)
    it 'sanitize_field_by_type sanitizes attachment file types' do
      field = { 'label' => 'AttachField', 'type' => Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment],
        'field_options' => { 'allowed_file_types' => [' PDF ', 'doc', '.XLS ', 'JPG', 'jpg', nil, ' '].to_json },
        'custom' => true }
      controller.send(:sanitize_field_by_type, field)
      file_types = field.dig('field_options', 'allowed_file_types')
      parsed = file_types.is_a?(String) ? JSON.parse(file_types) : file_types
      expect(parsed).to match_array(%w[.pdf .doc .xls .jpg])
    end

    # Coverage: parsed_fields_for_sanitize JSON::ParserError rescue (lines 57, 58)
    it 'parsed_fields_for_sanitize returns empty array for malformed JSON' do
      controller.params[controller.send(:cname)] = '{invalid json}'
      expect(Rails.logger).to receive(:error).with(/Failed to parse task fields JSON/)
      result = controller.send(:parsed_fields_for_sanitize)
      expect(result).to eq([])
    end

    it 'parsed_fields_for_sanitize parses JSON string into array' do
      controller.params[controller.send(:cname)] = [{ 'a' => 1 }].to_json
      result = controller.send(:parsed_fields_for_sanitize)
      expect(result).to eq([{ 'a' => 1 }])
    end

    it 'parsed_fields_for_sanitize returns raw array when not a string' do
      arr = [{ 'a' => 1 }]
      controller.params[controller.send(:cname)] = arr
      result = controller.send(:parsed_fields_for_sanitize)
      expect(result).to eq(arr)
    end

    it 'parsed_fields_for_sanitize returns empty array for blank params' do
      controller.params[controller.send(:cname)] = ''
      result = controller.send(:parsed_fields_for_sanitize)
      expect(result).to eq([])
    end

    # Coverage: task_field_limit_by_type
    it 'index returns field_limit_by_type with custom_formula when feature enabled (private API)' do
      allow(controller).to receive(:formula_or_attachment_field_supported?).and_return(true)
      stub_private_api
      get(:index, controller_params)
      assert_response(200)
      json = JSON.parse(@response.body)
      expect(json['meta']['field_limit_by_type']).to have_key('custom_formula')
      expect(json['meta']['field_limit_by_type']['custom_formula']).to eq(Itil::ItTaskFormField::FORMULA_FIELD_LIMIT)
    end

    it 'index does not return custom_formula in field_limit_by_type when feature disabled (private API)' do
      allow(controller).to receive(:formula_or_attachment_field_supported?).and_return(false)
      stub_private_api
      get(:index, controller_params)
      assert_response(200)
      json = JSON.parse(@response.body)
      expect(json['meta']['field_limit_by_type']).not_to have_key('custom_formula')
    end

    it("create custom field") do
      create_opts = { :label => Faker::Name.name, :position => task_fields.length, :type => 1004, :field_options => ({ :required_for_create => false, :required_for_closure => false }) }
      custom_field_hash = get_a_custom_field(create_opts)
      put(:update, construct_params(custom_field_hash))
      assert_response(200)
      updated_response = JSON.parse(@response.body)
      new_field = updated_response[root_key].detect { |x| (x["label"] == create_opts[:label]) }
      expect(true).to(eq(new_field.present?))
      expect(create_opts[:type]).to(eq(new_field["type"]))
      expect(create_opts[:field_options][:required_for_create].to_s).to(eq(new_field["field_options"]["required_for_create"]))
      expect(create_opts[:field_options][:required_for_closure].to_s).to(eq(new_field["field_options"]["required_for_closure"]))
    end
    it("custom default name") do
      create_opts = { :label => "\u0645\u0631\u062D\u0628\u0627", :position => task_fields.length, :type => 1004, :field_options => ({ :required_for_create => true, :required_for_closure => false }) }
      custom_field_hash = get_a_custom_field(create_opts)
      put(:update, construct_params(custom_field_hash))
      assert_response(200)
      updated_response = JSON.parse(@response.body)
      new_field = updated_response[root_key].detect { |x| (x["label"] == create_opts[:label]) }
      cf_field = updated_response[root_key].detect { |x| (x["name"] == "cf_") }
      expect(false).to(eq(cf_field.present?))
      expect(true).to(eq(new_field.present?))
      expect(create_opts[:type]).to(eq(new_field["type"]))
      expect(create_opts[:field_options][:required_for_create].to_s).to(eq(new_field["field_options"]["required_for_create"]))
      expect(create_opts[:field_options][:required_for_closure].to_s).to(eq(new_field["field_options"]["required_for_closure"]))
    end
    it("update custom field") do
      create_opts = { :label => Faker::Name.name, :position => task_fields.length, :type => 1004 }
      custom_field_hash = get_a_custom_field(create_opts)
      put(:update, construct_params(custom_field_hash))
      assert_response(200)
      @account.reload
      all_fields = task_fields
      update_opts = { :label => Faker::Name.name, :position => 1, :field_options => ({ :required_for_create => true, :required_for_closure => false }) }
      all_fields.detect { |x| (x[:label] == create_opts[:label]) }.merge!(update_opts)
      put(:update, construct_params(:ticket_task_field => all_fields.to_json))
      assert_response(200)
      updated_response = JSON.parse(@response.body)
      updated_field = updated_response[root_key].detect { |x| (x["label"] == update_opts[:label]) }
      expect(update_opts[:field_options][:required_for_create].to_s).to(eq(updated_field["field_options"]["required_for_create"]))
      expect(1).to(eq(updated_field["position"]))
    end
    it("delete custom field") do
      create_opts = { :label => Faker::Name.name, :position => task_fields.length, :type => 1004, :dom_type => "number" }
      custom_field_hash = get_a_custom_field(create_opts)
      put(:update, construct_params(custom_field_hash))
      assert_response(200)
      @account.reload
      all_fields = task_fields
      all_fields.detect { |x| (x[:label] == create_opts[:label]) }.merge!(:deleted => true)
      put(:update, construct_params(:ticket_task_field => all_fields.to_json))
      assert_response(200)
      updated_response = JSON.parse(@response.body)
      deleted_field = updated_response[root_key].detect { |x| (x["label"] == create_opts[:label]) }
      expect(false).to(eq(deleted_field.present?))
    end
    it("default field deletion") do
      all_fields = task_fields
      all_fields.detect { |x| x[:name].eql?("description") }.merge!(:action => "delete")
      put(:update, construct_params(:ticket_task_field => all_fields.to_json))
      assert_response(200)
      form.reload
      all_fields = task_fields
      note_field = all_fields.detect { |x| x[:name].eql?("description") }
      expect(true).to(eq(note_field.present?))
      expect(false).to(eq(note_field[:deleted]))
    end
    it("field limit check") do
      new_fields = []
      construct_field_limits(:it_task).each do |field|
        field[:field_limit].times do |_limit|
          (new_fields << construct_field_opts(:label => Faker::Name.name, :type => field[:type]))
        end
      end
      put(:update, construct_params(:ticket_task_field => new_fields.to_json))
      assert_response(400)
      error_msg = JSON.parse(@response.body)["message"]["error_msg"]
      expect(error_msg.join.include?("Max custom fields reached")).to(eq(true))
    end
    it('add ticket task custom status') do
      all_fields = task_fields
      new_custom_statuses = [{ value: 'To be completed' }, { value: 'Archived' }, { value: 'To be transferred' }]
      all_fields.detect { |x| (x[:name] == 'status') }[:choices] += new_custom_statuses
      put(:update, construct_params(ticket_task_field: all_fields.to_json))
      assert_response(200)
      status_field_choices = Account.current.ticket_task_form.fields.detect { |x| x.label == 'Status' }.choices
      expect(status_field_choices.size).to(eq(7))
    end
    it('add ticket task custom status greater than 50 characters, it will throw error') do
      all_fields = task_fields
      new_custom_statuses = [{ value: '@?DDY==#x3{}ZY7Zbg]vz-LDRw0g0QC.A&qn_-#Rz?7geLD}Uz,b=f,FHe8WCv5CfU+}T2D+2wfr2!Fa%+M?Xmy[b:AX}$}yiR;-i*yg2rSV}hh7xByZEURLcz,j+7wSxZh7mz9fEH8?yKL35B[?nnEi0bJBCDxmG:CME$%9mQ;umV}G(ykt1Yq%yP5:CPh#/Yv61+,&x$6+X--J&++t_A3QL*}-6FX[V(51V!;CuU4p{Pd/+(/+{UEHqfa0{b4.n0aNaUPhheP,.$KD#tmYd]H@2[!?0n1%6:Dtec-*bRVy' }]
      all_fields.detect { |x| (x[:name] == 'status') }[:choices] += new_custom_statuses
      put(:update, construct_params(ticket_task_field: all_fields.to_json))
      assert_response(400)
      error_msg = JSON.parse(@response.body)['message']['error_msg']
      expect(error_msg.join.include?('Status : choice length cannot exceed 50 characters')).to(eq(true))
    end
    it('add more than 50 ticket task custom statuses, it will throw error') do
      all_fields = task_fields
      new_custom_statuses = (1..50).map { |x| { value: "status_choice #{x}" } }
      all_fields.detect { |x| (x[:name] == 'status') }[:choices] += new_custom_statuses
      put(:update, construct_params(ticket_task_field: all_fields.to_json))
      assert_response(400)
      error_msg = JSON.parse(@response.body)['message']['error_msg']
      expect(error_msg.join.include?('Status : Exceeded active statuses count')).to(eq(true))
    end
    it('add duplicate statuses, it should throw error') do
      all_fields = task_fields
      new_custom_statuses = [{ value: 'Open' }]
      all_fields.detect { |x| (x[:name] == 'status') }[:choices] += new_custom_statuses
      put(:update, construct_params(ticket_task_field: all_fields.to_json))
      assert_response(400)
      error_msg = JSON.parse(@response.body)['message']['error_msg']
      expect(error_msg.join.include?('Status - Duplicate choices are not allowed')).to(eq(true))
    end
    it('duplicate soft deleted status by renaming current status, it should throw error') do
      status_to_be_renamed = 'To be renamed'
      soft_deleted_status = 'To be soft_deleted'
      all_fields = task_fields
      new_custom_statuses = [{ value: soft_deleted_status, choice_options: { deleted: true }}, { value: status_to_be_renamed }]
      all_fields.detect { |x| (x[:name] == 'status') }[:choices] += new_custom_statuses
      put(:update, construct_params(ticket_task_field: all_fields.to_json))
      @account.reload
      all_fields = form.fields.as_json
      rename_status = all_fields.detect { |x| (x['name'] == 'status') }['choices'].detect { |st| st['value'] == status_to_be_renamed }
      rename_status['value'] = soft_deleted_status
      put(:update, construct_params(ticket_task_field: all_fields.to_json))
      assert_response(400)
      error_msg = JSON.parse(@response.body)['message']['error_msg']
      expect(error_msg.join.include?("#{I18n.t('itil.it_tasks.form_fields.status.duplicate_soft_deleted_status')}")).to(eq(true))
    end
    it('should return error when empty value given for task status') do
      all_fields = task_fields
      new_custom_statuses = [{ value: '' }]
      all_fields.detect { |x| (x[:name] == 'status') }[:choices] += new_custom_statuses
      put(:update, construct_params(ticket_task_field: all_fields.to_json))
      assert_response(400)
      error_msg = JSON.parse(@response.body)['message']['error_msg']
      expect(error_msg.join.include?("#{I18n.t("js_translations.employee_onboarding.save_failure")}")).to(eq(true))
    end
    it('validate task statuses cache after update') do
      all_fields = task_fields
      new_custom_statuses = [{ value: 'To be completed' }]
      all_fields.detect { |x| (x[:name] == 'status') }[:choices] += new_custom_statuses
      put(:update, construct_params(ticket_task_field: all_fields.to_json))
      assert_response(200)
      expect(Account.current.task_statuses_from_cache(:ticket).count).to(eq(5))
      expect(Account.current.translated_task_statuses(:ticket).count).to(eq(5))
    end
    it('validate translated task statuses cache cleared after update') do
      all_fields = task_fields
      new_custom_statuses = [{ value: 'Ola enabled status', choice_options: { ola_timer: true } }, { value: 'To be soft_deleted', choice_options: { deleted: true }} ]
      all_fields.detect { |x| (x[:name] == 'status') }[:choices] += new_custom_statuses
      put(:update, construct_params(ticket_task_field: all_fields.to_json))
      assert_response(200)
      Account.current.clear_task_fields_from_cache(:ticket)
      status_after_update = Account.current.translated_task_statuses(:ticket).count
      active_status_after_update = Account.current.translated_task_statuses(:ticket).values.select { |st| st.active? }.count
      Account.current.clear_task_fields_from_cache(:ticket)
      expect(status_after_update).to(eq(6))
      expect(active_status_after_update).to(eq(5))
    end
    it("duplicate choice check") do
      choice_value = Faker::Name.name
      choice_opts = [{ :id => "1", :value => choice_value, :position => 1 }]
      create_opts = { :label => Faker::Name.name, :position => task_fields.length, :type => 1003, :choices => choice_opts }
      custom_field_hash = get_a_custom_field(create_opts)
      put(:update, construct_params(custom_field_hash))
      assert_response(200)
      @account.reload
      all_fields = task_fields
      dropdown = all_fields.detect { |x| (x[:label] == create_opts[:label]) }
      dropdown[:choices] = dropdown[:choices].dup.push(:id => "2", :value => choice_value)
      put(:update, construct_params(:ticket_task_field => all_fields.to_json))
      assert_response(400)
      error_msg = JSON.parse(@response.body)["message"]["error_msg"]
      expect(error_msg.join.include?("Duplicate choices are not allowed")).to(eq(true))
    end
    it("index due by in meta for ember source") do
      allow_any_instance_of(Itil::TicketTaskFieldsController).to(receive(:ember_source?).and_return(true))
      stub_private_api
      get(:index, controller_params)
      assert_response(200)
      response = JSON.parse(@response.body)
      expect(response["meta"].include?("due_time")).to(eq(true))
      stub_public_api
      allow_any_instance_of(Itil::TicketTaskFieldsController).to(receive(:ember_source?).and_return(false))
    end
    it("create custom field with prod to sb reverse sync") do
      begin
        (setup_workspace
        setup_sandbox
        create_opts = { :label => Faker::Name.name, :position => task_fields.length, :type => 1004, :field_options => ({ :required_for_create => false, :required_for_closure => false }) }
        custom_field_hash = get_a_custom_field(create_opts)
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          put(:update, construct_params(custom_field_hash))
          assert_response(200)
          expect(Sandbox::ReverseSyncWorker.jobs).not_to be_empty
        end
        Sidekiq::Worker.clear_all)
      ensure
        (remove_workspace
        remove_sandbox)
      end
    end
    it("default field placeholder updation in sandbox v2") do
      begin
        (setup_workspace
        allow_any_instance_of(Account).to(receive(:v2_prod?).and_return(true))
        put(:update, construct_params(:ticket_task_field => task_fields.to_json))
        assert_response(200))
      ensure
        remove_workspace
      end
    end

    it 'should list soft deleted status choices also when include_deleted_choices params is passed' do
      all_fields = task_fields
      new_custom_statuses = [{ value: 'Ola disabled' }, { value: 'ola enabled deleted status', choice_options: { deleted: true }}, { value: 'Ola disabled' }, { value: 'ola disabled deleted status', choice_options: { deleted: true }}]
      all_fields.detect { |x| (x[:name] == 'status') }[:choices] += new_custom_statuses
      put(:update, construct_params(ticket_task_field: all_fields.to_json))
      @account.reload
      Account.current.clear_task_fields_from_cache(:ticket)
      expect(Account.current.translated_task_statuses(:ticket).count).to eq(8)
      stub_private_api
      original_wrapper = controller.class._wrapper_options
      controller.class.wrap_parameters false
      get :index, controller_params({ include_deleted_choices: true })
      assert_response(200)
      controller.class._wrapper_options = original_wrapper
      response = JSON.parse(@response.body)
      expect(response['ticket_task_fields'].detect { |x| (x['name'] == 'status') }['choices'].count).to eq(4)
      ensure
        stub_public_api
    end

    it 'should enqueue worker to update task due by when ola timer of a status is updated' do
      all_fields = task_fields
      new_custom_statuses = [{ value: 'Ola enabled', choice_options: { ola_timer: true } }, { value: 'Ola disabled', choice_options: { ola_timer: false } } ]
      all_fields.detect { |x| (x[:name] == 'status') }[:choices] += new_custom_statuses
      put(:update, construct_params(ticket_task_field: all_fields.to_json))
      assert_response(200)
      @account.reload
      all_fields = task_fields
      updated_status = all_fields.detect { |x| (x[:name] == 'status') }[:choices]
      updated_status.find { |status| status.value == 'Ola enabled' }.choice_options['ola_timer'] = false
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        put(:update, construct_params(ticket_task_field: all_fields.to_json))
        assert_response(200)
        expect(Task::TaskOlaUpdate.jobs).not_to be_empty
      end
      Sidekiq::Worker.clear_all
    end

    it 'should update custom field placeholder text and retrieve it' do
      create_opts = { label: Faker::Name.name, placeholder: 'test placeholder', position: task_fields.length, type: 1004, field_options: ({ required_for_create: false, required_for_closure: false }) }
      custom_field_hash = get_a_custom_field(create_opts)
      put(:update, construct_params(custom_field_hash))
      assert_response(200)
      updated_response = JSON.parse(@response.body)
      new_field = updated_response[root_key].detect { |x| (x['label'] == create_opts[:label]) }
      expect(true).to(eq(new_field.present?))
      expect(create_opts[:placeholder]).to(eq(new_field['placeholder']))
    end

    it 'should get field name with proper escaping script tags' do
      @account.features.custom_translations.create
      create_opts = { label: CGI.escapeHTML('<img src=x onerror=confirm()>'), placeholder: CGI.escapeHTML('<img src=x onerror=confirm()>'), position: task_fields.length, type: 1004, field_options: ({ required_for_create: false, required_for_closure: false }) }
      custom_field_hash = get_a_custom_field(create_opts)
      put(:update, construct_params(custom_field_hash))
      assert_response(200)
      updated_response = JSON.parse(@response.body)
      new_field = updated_response[root_key].detect { |x| (x['label'] == create_opts[:label]) }
      expect(true).to(eq(new_field.present?))
      expect(create_opts[:placeholder]).to(eq(new_field['placeholder']))
      @account.features.custom_translations.destroy
    end

    it 'should return the field label if key present in custom field translation' do
      Account.current.features.custom_translations.create
      file_name = "translations_#{Account.current.id}_en.yml"
      label_name = Faker::Name.name
      custom_yml = CustomTranslate.convert_to_string_io({CGI.escapeHTML('<img src=x onerror=confirm()>') => label_name}, 'en')
      attachment_record = Account.current.itil_attachments.custom_translations.new({
        content: custom_yml, content_file_name: file_name,
        description: 'en', attachable_id: Account.current.id
      })
      attachment_record.save!
      memcache_key = MemcacheKeys.multi_key(:custom_translations, Account.current.id, 'en')
      MemcacheKeys.delete_from_cache(memcache_key)
      key = :"@custom_translations_#{Language.by_code('en').id}"
      Account.current.remove_instance_variable(key) if Account.current.instance_variable_defined?(key)
      Thread.current[:custom_labels] = nil

      create_opts = { label: CGI.escapeHTML('<img src=x onerror=confirm()>'), placeholder: CGI.escapeHTML('<img src=x onerror=confirm()>'), position: task_fields.length, type: 1004, field_options: ({ required_for_create: false, required_for_closure: false }) }
      custom_field_hash = get_a_custom_field(create_opts)
      put(:update, construct_params(custom_field_hash))
      assert_response(200)
      updated_response = JSON.parse(@response.body)
      new_field = updated_response[root_key].detect { |x| (x['label'] == label_name) }
      expect(true).to(eq(new_field.present?))
      expect(create_opts[:placeholder]).to(eq(new_field['placeholder']))
    ensure
      Itil::Attachment.translation_for('en').destroy!
      Account.current.features.custom_translations.destroy
    end

    def setup_workspace
      workspace_setup('change')
      allow(Workspace).to receive(:current_workspace).and_return(global_workspace)
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      allow_any_instance_of(Workspace).to receive(:global_workspace?).and_return(true)
    end
    def setup_sandbox
      allow_any_instance_of(Account).to receive(:has_sandbox?).and_return(true)
      @account.enable_sandbox_v2!
      @account.enable_sandbox_v3!
    end
    def remove_workspace

    end
    def remove_sandbox
      @account.clear_sandbox_v2!
      @account.clear_sandbox_v3!
    end
    def task_fields
      Itil::ItTaskFormFieldBlueprint.render_as_hash(form.active_fields, :view => :private_api)
    end

    def root_key
      "ticket_task_fields".freeze
    end

    def form
      @account.send("#{mod}_task_form")
    end
  end
end
