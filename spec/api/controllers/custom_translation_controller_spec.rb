# frozen_string_literal: true
require 'spec_helper'
RSpec.describe CustomTranslationController, type: :controller, v2_controller: true do
  include DateTimeFormatter
  include Ticket::TicketFieldsTestHelper
  include FormFieldTestHelper

  before { setup }

  def get_float_value(hash, key)
    Float(hash[key] || '0')
  end

  it 'should download default translation file' do
    CustomTranslate.enable!
    Account.current.enable_pirate_language!
    get(:download_default, format: 'json')
    expect('application/x-yaml').to(eq(response.header['Content-Type']))
    expect('binary').to(eq(response.headers['Content-Transfer-Encoding']))
    assert_response(200)
  end
  it 'should accept only yml file format' do
    file = Rack::Test::UploadedFile.new('spec/fixtures/files/image4kb.png', 'image/png')
    class << file
      (attr_reader(:tempfile))
    end
    post(:upload, params: { file: file, lang: 'en', format: 'json' })
    assert_response(422)
  end
  it 'should upload translation file' do
    file = Rack::Test::UploadedFile.new('spec/fixtures/files/custom_translation/translation.yml', 'yml')
    class << file
      (attr_reader(:tempfile))
    end
    post(:upload, params: { file: file, lang: 'en', format: 'json' })
    expect(file.original_filename).to(eq(Itil::Attachment.translation_for('en').content_file_name))
    assert_response(200)
  end

  it 'should update account-data-version after upload' do
    file = Rack::Test::UploadedFile.new('spec/fixtures/files/custom_translation/translation.yml', 'yml')
    class << file
      (attr_reader(:tempfile))
    end
    old_version = DataVersion::Account.get(@account.id)
    post(:upload, params: { file: file, lang: 'en', format: 'json' })
    expect(DataVersion::Account.get(@account.id)).to_not(eq(old_version))
    assert_response(200)
  end

  context 'when uploaded file is already present' do
    before_all do
      @account = Account.fetch_by_id(@account.id)
      file = Rack::Test::UploadedFile.new('spec/fixtures/files/custom_translation/translation.yml', 'yml')
      Itil::Attachment.custom_translations.create(description: 'en', content: file)
    end

    it 'should replace existing translation files upon reuploading' do
      file = Rack::Test::UploadedFile.new('spec/fixtures/files/custom_translation/translation.yml', 'yml')
      class << file
        (attr_reader(:tempfile))
      end
      old_id = Itil::Attachment.translation_for('en').id
      post(:upload, params: { file: file, lang: 'en', format: 'json' })
      expect(old_id).to(eq(Itil::Attachment.translation_for('en').id))
      assert_response(200)
    end

    it 'should render translated languages' do
      get(:translated_languages, format: 'json')
      match_json([['en', true]])
      assert_response(200)
    end

    it 'should render translated languages as outdated' do
      CustomTranslate.enable!
      CustomTranslate.mark_outdated!
      get(:translated_languages, format: 'json')
      CustomTranslate.mark_all_updated!
      match_json([['en', false]])
      assert_response(200)
    end

    it 'should render meta for uploaded language' do
      attachment_record = Itil::Attachment.translation_for('en')
      get(:manage, params: { lang: 'en', format: 'json' })
      match_json(yml_file: attachment_record['content_file_name'], created_at: formated_date(attachment_record.created_at, include_year: true))
      assert_response(200)
    end

    it 'should render yml_file as null for non-uploaded language' do
      get(:manage, params: { lang: 'es', format: 'json' })
      match_json(yml_file: nil)
      assert_response(200)
    end
  end

  it 'should download the correct translation file' do
    file = Rack::Test::UploadedFile.new('spec/fixtures/files/custom_translation/translation.yml', 'yml')
    class << file
      (attr_reader(:tempfile))
    end
    post(:upload, params: { file: file, lang: 'en', format: 'json' })
    put(:download, params: { lang: 'en', format: 'json' })
    assert_includes(response.body, 'Hello world')
    expect('application/x-yaml').to(eq(response.header['Content-Type']))
    expect('binary').to(eq(response.headers['Content-Transfer-Encoding']))
    assert_response(200)
  end

  it 'should delete translation file' do
    put(:reset, params: { lang: 'en', format: 'json' })
    expect(nil).to(eq(Itil::Attachment.translation_for('en')))
    assert_response(200)
  end
  it 'should throw error when file is nil or upload attachment fails' do
    file = nil
    class << file
      (attr_reader(:tempfile))
    end
    post(:upload, params: { file: file, lang: 'en', format: :json })
    assert_response(422)
  end
  it 'should return translated value for ticket fields if key is present' do
    file = Rack::Test::UploadedFile.new('spec/fixtures/files/custom_translation/translation.yml', 'yml')
    post(:upload, params: { file: file, lang: 'en', format: 'json' })
    Thread.current[:custom_labels] = nil
    expect('Hello world').to(eq(CustomTranslate.label('test')))
    expect(file.original_filename).to(eq(Itil::Attachment.translation_for('en').content_file_name))
    assert_response(200)
    Itil::Attachment.translation_for('en').destroy!
  end
  it 'should return default/self value for ticket fields if key is not present' do
    file = Rack::Test::UploadedFile.new('spec/fixtures/files/custom_translation/translation.yml', 'yml')
    post(:upload, params: { file: file, lang: 'en', format: 'json' })
    Thread.current[:custom_labels] = nil
    expect('test_key_missing').to(eq(CustomTranslate.label('test_key_missing')))
    expect(file.original_filename).to(eq(Itil::Attachment.translation_for('en').content_file_name))
    assert_response(200)
    Itil::Attachment.translation_for('en').destroy!
  end
  it 'should enable the custom translation feature' do
    Account.current.enable_pirate_language!
    post(:primary_language, params: { custom_translation: en_module_names })
    Thread.current[:custom_labels] = nil
    expect(true).to(eq(CustomTranslate.enabled?))
    Itil::Attachment.translation_for('en').destroy!
    Account.current.clear_pirate_language!
  end
  it 'should allow to submit the new custom translation module form with all values' do
    CustomTranslate.enable!
    Account.current.enable_pirate_language!
    post(:primary_language, params: { custom_translation: en_module_names })
    expect("translations_#{Account.current.id}_#{en_module_names[:lang]}.yml").to(eq(Itil::Attachment.translation_for('en').content_file_name))
    expect(en_module_names['module_names'][:Ticket]).to(eq(I18n.t('admin.workflow.modules.ticket')))
    expect("Manage #{en_module_names["module_names"][:Ticket]} Closure Rules").to(eq(I18n.t('admin.roles.privilege.manage_closure_rules')))
    Itil::Attachment.translation_for('en').destroy!
    Account.current.clear_pirate_language!
  end

  it 'should return module names for ember if feature is present' do
    CustomTranslate.enable!
    Account.current.enable_pirate_language!
    post(:primary_language, params: { custom_translation: en_module_names })
    expect("translations_#{Account.current.id}_#{en_module_names[:lang]}.yml").to(eq(Itil::Attachment.translation_for('en').content_file_name))
    module_names = CustomTranslate.module_names
    expect(en_module_names['module_names'][:Ticket]).to(eq(module_names['module_names'][:Ticket]))
    Itil::Attachment.translation_for('en').destroy!
    Account.current.clear_pirate_language!
  end
  it 'should return the default module names for ember if feature is not present' do
    CustomTranslate.enable!
    Account.current.enable_pirate_language!
    post(:primary_language, params: { custom_translation: en_module_names })
    Account.current.clear_pirate_language!
    module_names = CustomTranslate.module_names
    expect('Ticket').to(eq(module_names['module_names'][:Ticket]))
    Itil::Attachment.translation_for('en').destroy!
  end
  it 'should translate the hard-coded module names if key is present else returns the default name' do
    CustomTranslate.enable!
    Account.current.enable_pirate_language!
    module_names_temp = { lang: 'en' }
    module_names_temp['module_names'] = { Ticket: 'Ticket Update', Incident: '', Service_Request: '', Tickets: '', Incidents: '', Service_Requests: '', Change: '', Changes: '', Release: '', Releases: '', Asset: '', Configuration_Item: '', CI: '', Assets: '', Configuration_Items: '', CIs: '', Contract: '', Contracts: '', Solution: '', Solutions: '', Announcement: '', Announcements: '', Service_Catalog: '', Service_Category: '', Service_Item: '', Service_Catalogs: '', Service_Categories: '', Service_Items: '', Agent: '', Agents: '', Requester: '', Requesters: '', Department: '', Departments: '', Role: '', Roles: '', CAB: '', CABs: '', Change_Advisory_Board: '', Change_Advisory_Boards: '' }
    post(:primary_language, params: { custom_translation: module_names_temp })
    expect(module_names_temp['module_names'][:Ticket]).to(eq(CustomTranslate.module_name_or_self('Ticket')))
    expect('check').to(eq(CustomTranslate.module_name_or_self('check')))
    Itil::Attachment.translation_for('en').destroy!
    Account.current.clear_pirate_language!
  end
  it 'should allow to submit the custom translation module form with empty values or missing keys' do
    CustomTranslate.enable!
    Account.current.enable_pirate_language!
    module_names_temp = { lang: 'en' }
    module_names_temp['module_names'] = { Ticket: '', Incident: '', Service_Request: '', Tickets: '', Incidents: '', Service_Requests: '', Change: '', Changes: '', Release: '', Releases: '', Asset: '', Configuration_Item: '', CI: '', Assets: '', Configuration_Items: '', CIs: '', Contract: '', Contracts: '', Solution: '', Solutions: '', Announcement: '', Announcements: '', Service_Catalog: '', Service_Category: '', Service_Item: '', Service_Catalogs: '', Service_Categories: '', Service_Items: '', Agent: '', Agents: '', Requester: '', Requesters: '', Department: '', Departments: '', Role: '', Roles: '', CAB: '', CABs: '', Change_Advisory_Board: '', Change_Advisory_Boards: '' }
    post(:primary_language, params: { custom_translation: module_names_temp })
    expect("translations_#{Account.current.id}_#{module_names_temp[:lang]}.yml").to(eq(Itil::Attachment.translation_for('en').content_file_name))
    expect('Ticket').to(eq(I18n.t('admin.workflow.modules.ticket')))
    expect('Problem').to(eq(I18n.t('admin.workflow.modules.problem')))
    expect('Manage Ticket Closure Rules').to(eq(I18n.t('admin.roles.privilege.manage_closure_rules')))
    Itil::Attachment.translation_for('en').destroy!
    Account.current.clear_pirate_language!
  end
  it 'should allow to update the values in custom translation module form' do
    CustomTranslate.enable!
    Account.current.enable_pirate_language!
    file_name = "translations_#{Account.current.id}_#{en_module_names[:lang]}.yml"
    custom_yml = CustomTranslate.convert_to_string_io(en_module_names, en_module_names[:lang])
    attachment_record = Account.current.itil_attachments.custom_translations.new(content: custom_yml, content_file_name: file_name, description: 'en', attachable_id: Account.current.id)
    attachment_record.save!
    old_id = Itil::Attachment.translation_for('en').id
    post(:primary_language, params: { custom_translation: en_module_names })
    expect(old_id).to(eq(Itil::Attachment.translation_for('en').id))
    expect(en_module_names['module_names'][:Ticket]).to(eq(I18n.t('admin.workflow.modules.ticket')))
    Itil::Attachment.translation_for('en').destroy!
    Account.current.clear_pirate_language!
  end
  it 'should display the customized values when feature is enabled and default values when feature is disabled' do
    CustomTranslate.enable!
    Account.current.enable_pirate_language!
    post(:primary_language, params: { custom_translation: en_module_names })
    expect("translations_#{Account.current.id}_#{en_module_names[:lang]}.yml").to(eq(Itil::Attachment.translation_for('en').content_file_name))
    expect(en_module_names['module_names'][:Ticket]).to(eq(I18n.t('admin.workflow.modules.ticket')))
    expect("Manage #{en_module_names["module_names"][:Ticket]} Closure Rules").to(eq(I18n.t('admin.roles.privilege.manage_closure_rules')))
    Account.current.clear_pirate_language!
    expect('Ticket').to(eq(I18n.t('admin.workflow.modules.ticket')))
    expect('Manage Ticket Closure Rules').to(eq(I18n.t('admin.roles.privilege.manage_closure_rules')))
    Itil::Attachment.translation_for('en').destroy!
  end
  it 'should throw error when pirate language feature is disabled' do
    Account.current.clear_pirate_language!
    post(:primary_language, params: { custom_translation: en_module_names, format: :json })
    assert_response(403)
    response_data = parse_response(response.body).deep_symbolize_keys
    expect('The Pirate Language feature(s) is/are not supported in your plan. Please upgrade your account to use it.').to(eq(response_data[:message]))
  end
  it 'should_update_the_existing_translation_files_and_mark_them_as_updated' do
    file = Rack::Test::UploadedFile.new('spec/fixtures/files/custom_translation/translation.yml', 'yml')
    class << file
      (attr_reader(:tempfile))
    end
    field_value = Paperclip::StringioAdapter.new(StringIO.new(Psych.dump(file.tempfile)))
    attachment_record = Account.current.itil_attachments.custom_translations.new(content: field_value, content_file_name: file.original_filename, description: 'en', attachable_id: Account.current.id)
    attachment_record.save!
    CustomTranslate.mark_outdated!
    old_record = Itil::Attachment.translation_for('en')
    new_field_value = Paperclip::StringioAdapter.new(StringIO.new(Psych.dump(file.tempfile)))
    old_record.update(content: new_field_value, content_file_name: file.original_filename)
    get(:translated_languages, format: 'json')
    response_data = JSON.parse(response.body)
    expect(['en', true]).to(eq(response_data.first))
    assert_response(200)
  end
  it 'should download default translation file with ticket fields' do
    begin
      (CustomTranslate.enable!
       Account.current.enable_pirate_language!
       create_ticket_fields
       get(:download_default, format: 'json')
       expect('application/x-yaml').to(eq(response.header['Content-Type']))
       expect('binary').to(eq(response.headers['Content-Transfer-Encoding']))
       assert_response(200))
    ensure
      (CustomTranslate.disable!
       Account.current.clear_pirate_language!
       Account.current.ticket_fields.custom_fields.destroy_all)
    end
  end
  it 'should download default translation file with pcr fields and custom status choices' do
    begin
      (CustomTranslate.enable!
       Account.current.enable_pirate_language!
       create_itil_status(type: 'Itil::ReleaseField')
       create_itil_status(type: 'Itil::ProblemField')
       create_itil_status(type: 'Itil::ChangeField')
       create_itil_status(type: 'Itil::ReleaseField')
       get(:download_default, format: 'json')
       expect('application/x-yaml').to(eq(response.header['Content-Type']))
       expect('binary').to(eq(response.headers['Content-Transfer-Encoding']))
       assert_response(200))
    ensure
      (CustomTranslate.disable!
       Account.current.clear_pirate_language!)
    end
  end
  it 'should download default translation file with task custom fields' do
    begin
      (CustomTranslate.enable!
       timesheet_form_setup
       create_custom_fields
       get(:download_default, format: 'json')
       expect('application/x-yaml').to(eq(response.header['Content-Type']))
       expect('binary').to(eq(response.headers['Content-Transfer-Encoding']))
       assert_response(200))
    ensure
      (CustomTranslate.disable!
       delete_custom_fields)
    end
  end
  def en_module_names
    module_names = { lang: 'en' }
    module_names['module_names'] = { Ticket: 'Ticket Update', Incident: 'Incident Update', Service_Request: 'Service Request Update', Tickets: 'Tickets Update', Incidents: 'Incidents Update', Service_Requests: 'Service Requests Update', Problem: 'Problem Update', Problems: 'Problems Update', Change: 'Change Update', Changes: 'Changes Update', Release: 'Release Update', Releases: 'Releases Update', Asset: 'Asset Update', Configuration_Item: 'Configuration Item Update', CI: 'CI Update', Assets: 'Assets Update', Configuration_Items: 'Configuration Items Update', CIs: 'CIs Update', Contract: 'Contract Update', Contracts: 'Contracts Update', Solution: 'Solution Update', Solutions: 'Solutions Update', Announcement: 'Announcement Update', Announcements: 'Announcements Update', Service_Catalog: 'Service Catalog Update', Service_Category: 'Service Category Update', Service_Item: 'Service Item Update', Service_Catalogs: 'Service Catalogs Update', Service_Categories: 'Service Categories Update', Service_Items: 'Service Items Update', Agent: 'Agent Update', Agents: 'Agents Update', Requester: 'Requester Update', Requesters: 'Requesters Update', Department: 'Department Update', Departments: 'Departments Update', Role: 'Role Update', Roles: 'Roles Update', CAB: 'CAB Update', CABs: 'CABs Update', Change_Advisory_Board: 'Change Advisory Board Update', Change_Advisory_Boards: 'Change Advisory Boards Update' }
    module_names
  end

  describe 'Data version reset' do
    before(:each) do
      stub_private_api
    end

    it 'should reset ticket, problem, change and release fields data version when translation file is uploaded' do
      redis_hash = BaseRedis.get_full_hash(DataVersion::Account.key(Account.current.id)) || {}
      old_ticket_version = get_float_value(redis_hash, 'TF')
      old_problem_version = get_float_value(redis_hash, 'PF')
      old_change_version = get_float_value(redis_hash, 'CF')
      old_release_version = get_float_value(redis_hash, 'RF')
      file = Rack::Test::UploadedFile.new('spec/fixtures/files/custom_translation/translation.yml', 'yml')
      class << file
        attr_reader :tempfile
      end
      post :upload, params: { file: file, lang: 'en', format: 'json' }
      redis_hash = BaseRedis.get_full_hash(DataVersion::Account.key(Account.current.id))
      expect(get_float_value(redis_hash, 'TF')).to be > old_ticket_version
      expect(get_float_value(redis_hash, 'PF')).to be > old_problem_version
      expect(get_float_value(redis_hash, 'CF')).to be > old_change_version
      expect(get_float_value(redis_hash, 'RF')).to be > old_release_version
    end

    it 'should reset ticket, problem, change and release fields data version when pirate language is updated' do
      @account.enable_pirate_language!
      allow_any_instance_of(Account).to(receive(:pirate_language?).and_return(true))
      redis_hash = BaseRedis.get_full_hash(DataVersion::Account.key(@account.id)) || {}
      old_ticket_version = get_float_value(redis_hash, 'TF')
      old_problem_version = get_float_value(redis_hash, 'PF')
      old_change_version = get_float_value(redis_hash, 'CF')
      old_release_version = get_float_value(redis_hash, 'RF')
      post :primary_language, params: { custom_translation: en_module_names }
      redis_hash = BaseRedis.get_full_hash(DataVersion::Account.key(@account.id))
      expect(get_float_value(redis_hash, 'TF')).to be > old_ticket_version
      expect(get_float_value(redis_hash, 'PF')).to be > old_problem_version
      expect(get_float_value(redis_hash, 'CF')).to be > old_change_version
      expect(get_float_value(redis_hash, 'RF')).to be > old_release_version
    ensure
      Itil::Attachment.translation_for('en').destroy!
      @account.clear_pirate_language!
    end
  end

  private

  def create_custom_fields
    delete_custom_fields
    create_custom_field(:string)
    create_custom_field(:bigint)
    create_custom_field(:date)
    create_custom_field(:boolean)
    create_custom_field(:dropdown)
  end

  def timesheet_form_setup
    Account.current.time_sheet_form.destroy if Account.current.time_sheet_form
    time_sheet_form = Account.current.build_time_sheet_form(name: 'Time Sheet Form'.freeze, fields: FormService::TimeSheetFields.get_default_fields)
    time_sheet_form.save!
  end

  def form
    @account.ticket_task_form
  end
  def field_class
    Itil::ItTaskFormField
  end
  def create_itil_status(params)
    status_custom_field = @account.itil_fields.where("field_type = 'default_status' AND type = ? ", params[:type]).first
    FactoryBot.create(:itil_status, custom_field_type: params[:type], custom_field_id: status_custom_field.id, deleted: ((params[:deleted] or 0)))
  end
  def create_ticket_fields
    create_custom_field_dropdown
    create_dependent_custom_field(%w[test_custom_country test_custom_state test_custom_city])
    create_multiselect_dropdown_field
  end
end
