# frozen_string_literal: true

require 'spec_helper'

describe CustomTranslate do
  include AttachmentHelper
  include TimeTrackingServiceHelper

  setup :activate_authlogic

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    stub_attachment_virus_check
  end

  it 'retun nil if field label is nil' do
    field_label = nil
    unescaped_value = CustomTranslate.unescaped_label(field_label)
    unescaped_value.should eql nil
  end

  it 'should return the field label if custom field translation feature not present' do
    Account.current.features.custom_translations.destroy
    field_label = 'test label'
    unescaped_value = CustomTranslate.unescaped_label(field_label)
    unescaped_value.should eql field_label
  end

  it 'should return the field label if key present in custom field translation' do
    Account.current.features.custom_translations.create
    file_name = "translations_#{Account.current.id}_en.yml"
    custom_yml = CustomTranslate.convert_to_string_io({'label_1' => 'label 1 &', 'label_2' => 'label 2 &amp;'}, 'en')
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
    CustomTranslate.unescaped_label('label_1').should eql 'label 1 &'
    CustomTranslate.unescaped_label('label_2').should eql 'label 2 &amp;'
  ensure
    Itil::Attachment.translation_for('en').destroy!
    Account.current.features.custom_translations.destroy
  end

  it 'should return the unescaped field label if key not present in custom field translation' do
    Account.current.features.custom_translations.create
    field_label = 'test label &amp; &lt; &gt;'
    Thread.current[:custom_labels] = nil
    memcache_key = MemcacheKeys.multi_key(:custom_translations, Account.current.id, 'en')
    MemcacheKeys.delete_from_cache(memcache_key)
    key = :"@custom_translations_#{Language.by_code('en').id}"
    Account.current.remove_instance_variable(key) if Account.current.instance_variable_defined?(key)
    unescaped_value = CustomTranslate.unescaped_label(field_label)
    unescaped_value.should eql 'test label & < >'
  ensure
    Account.current.features.custom_translations.destroy
  end

  describe '#generate_yml' do
    before do
      Account.current.time_sheet_form.destroy if Account.current.time_sheet_form
      time_sheet_form = Account.current.build_time_sheet_form(name: 'Time Sheet Form'.freeze, fields: FormService::TimeSheetFields.get_default_fields)
      time_sheet_form.save!
    end

    it 'should return field yml' do
      Account.current.features.custom_translations.create
      Thread.current[:custom_labels] = nil
      memcache_key = MemcacheKeys.multi_key(:custom_translations, Account.current.id, 'en')
      MemcacheKeys.delete_from_cache(memcache_key)
      key = :"@custom_translations_#{Language.by_code('en').id}"
      Account.current.remove_instance_variable(key) if Account.current.instance_variable_defined?(key)
      CustomTranslate.generate_yml
    ensure
      Account.current.features.custom_translations.destroy
    end

    it 'should return field yml properly even with advanced_time_tracking enabled (MSP)' do
      Account.current.features.custom_translations.create
      allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).and_call_original
      allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).with('advanced_time_tracking').and_return(true)
      allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(msp_form_response)
      Thread.current[:custom_labels] = nil
      memcache_key = MemcacheKeys.multi_key(:custom_translations, Account.current.id, 'en')
      MemcacheKeys.delete_from_cache(memcache_key)
      key = :"@custom_translations_#{Language.by_code('en').id}"
      Account.current.remove_instance_variable(key) if Account.current.instance_variable_defined?(key)
      CustomTranslate.generate_yml
    ensure
      Account.current.features.custom_translations.destroy
    end

    it 'should return field yml properly with custom fields even with advanced_time_tracking enabled (MSP)' do
      Account.current.features.custom_translations.create
      allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).and_call_original
      allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).with('advanced_time_tracking').and_return(true)
      allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(msp_form_response_with_custom_fields)
      Thread.current[:custom_labels] = nil
      memcache_key = MemcacheKeys.multi_key(:custom_translations, Account.current.id, 'en')
      MemcacheKeys.delete_from_cache(memcache_key)
      key = :"@custom_translations_#{Language.by_code('en').id}"
      Account.current.remove_instance_variable(key) if Account.current.instance_variable_defined?(key)
      CustomTranslate.generate_yml
    ensure
      Account.current.features.custom_translations.destroy
    end

    it 'should not throw error if the TT service is not available' do
      Account.current.features.custom_translations.create
      allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).and_call_original
      allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).with('advanced_time_tracking').and_return(true)
      allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(nil)
      Thread.current[:custom_labels] = nil
      memcache_key = MemcacheKeys.multi_key(:custom_translations, Account.current.id, 'en')
      MemcacheKeys.delete_from_cache(memcache_key)
      key = :"@custom_translations_#{Language.by_code('en').id}"
      Account.current.remove_instance_variable(key) if Account.current.instance_variable_defined?(key)
      CustomTranslate.generate_yml
    ensure
      Account.current.features.custom_translations.destroy
    end

    it 'should skip non-dropdown fields when processing choices' do
      Account.current.features.custom_translations.create
      allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).and_call_original
      allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).with('advanced_time_tracking').and_return(true)
      test_instance = Class.new do
        include TimeTracking::Actions::TimeEntryFormActions
        def default_field?(field); false; end
      end.new
      mock_form_response = { time_tracking_form: { fields: [{ label: 'Text Field', type: 1001, choices: [{ value: 'Should Not Be Included' }] }] } }
      allow(test_instance).to receive(:get_tt_time_sheet_form).and_return(mock_form_response)
      result = test_instance.tt_form_custom_field_labels
      expect(result).to include('Text Field')
      expect(result).not_to include('Should Not Be Included')
    ensure
      Account.current.features.custom_translations.destroy
    end

    it 'should add dropdown choice values to labels array' do
      Account.current.features.custom_translations.create
      allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).and_call_original
      allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).with('advanced_time_tracking').and_return(true)
      test_instance = Class.new do
        include TimeTracking::Actions::TimeEntryFormActions
        def default_field?(field); false; end
      end.new
      mock_form_response = { time_tracking_form: { fields: [{ label: 'Priority', type: 1003, choices: [{ value: 'High' }, { value: 'Medium' }, { value: 'Low' }] }] } }
      allow(test_instance).to receive(:get_tt_time_sheet_form).and_return(mock_form_response)
      result = test_instance.tt_form_custom_field_labels
      expect(result).to include('Priority')
      expect(result).to include('High', 'Medium', 'Low')
    ensure
      Account.current.features.custom_translations.destroy
    end

    it 'should cover line 18: iterate through dropdown field choices' do
      Account.current.features.custom_translations.create
      allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).and_call_original
      allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).with('advanced_time_tracking').and_return(true)
      test_instance = Class.new do
        include TimeTracking::Actions::TimeEntryFormActions
        def default_field?(field); false; end
      end.new
      mock_form_response = { time_tracking_form: { fields: [{ label: 'Status', type: 1003, choices: [{ value: 'Open' }, { value: 'In Progress' }, { value: 'Resolved' }, { value: 'Closed' }] }] } }
      allow(test_instance).to receive(:get_tt_time_sheet_form).and_return(mock_form_response)
      result = test_instance.tt_form_custom_field_labels
      expect(result).to include('Status')
      expect(result).to include('Open', 'In Progress', 'Resolved', 'Closed')
      expected_labels = ['Open', 'In Progress', 'Resolved', 'Closed']
      expect(result.count { |label| expected_labels.include?(label) }).to eq(4)
    ensure
      Account.current.features.custom_translations.destroy
    end

    it 'should cover line 18: handle dropdown field with nil choices' do
      Account.current.features.custom_translations.create
      allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).and_call_original
      allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).with('advanced_time_tracking').and_return(true)
      test_instance = Class.new do
        include TimeTracking::Actions::TimeEntryFormActions
        def default_field?(field); false; end
      end.new
      mock_form_response = { time_tracking_form: { fields: [{ label: 'EmptyDropdown', type: 1003, choices: nil }] } }
      allow(test_instance).to receive(:get_tt_time_sheet_form).and_return(mock_form_response)
      result = test_instance.tt_form_custom_field_labels
      expect(result).to include('EmptyDropdown')
      expect(result.size).to eq(1)
    ensure
      Account.current.features.custom_translations.destroy
    end

    context 'Generate YML for task custom statuses' do
      before_all do
        Account.current.features.custom_translations.create
        Thread.current[:custom_labels] = nil
        memcache_key = MemcacheKeys.multi_key(:custom_translations, Account.current.id, 'en')
        MemcacheKeys.delete_from_cache(memcache_key)
        key = :"@custom_translations_#{Language.by_code('en').id}"
        Account.current.remove_instance_variable(key) if Account.current.instance_variable_defined?(key)

        new_custom_statuses = [{ id: 11, value: 'Ola enabled status', position: 4, custom: true, editable: true, choice_options: { ola_timer: 'true', deleted: 'false'}},
                               { id: 12, value: 'Ola disabled status', position: 5, custom: true, editable: true, choice_options: { ola_timer: 'false', deleted: 'false'}},
                               { id: 13, value: 'Ola enabled deleted status', position: 6, custom: true, editable: true, choice_options: { ola_timer: 'true', deleted: 'true'}},
                               { id: 14, value: 'Ola disabled deleted status', position: 7, custom: true, editable: true, choice_options: { ola_timer: 'false', deleted: 'true'}}]
        task_fields = @account.ticket_task_form.fields.as_json
        task_fields.detect { |field|  field['name'] == 'status' }['choices'] += new_custom_statuses
        @account.ticket_task_form.update({fields: task_fields })
        @account.clear_task_fields_from_cache(:ticket)
      end

      it 'should return task custom statuses for TPCR even if old projects are there' do
        Account.current.features.project.create
        CustomTranslate.generate_yml
      end
    end

    context 'when itil module feature is present' do
      before do
        allow(Account.current).to receive(:features_included?).with(:project).and_return(false)
        allow(Account.current).to receive(:features_included?).with(:default_category).and_return(true)
        allow(Account.current).to receive(:features_included?).with(:itil_modules).and_return(true)
      end

      it 'should return PCR related labels' do
        response = CustomTranslate.generate_yml
        expect(response).to include('Minor', 'Standard', 'Emergency')
      end
    end

    context 'when itil module feature is not present' do
      before do
        allow(Account.current).to receive(:features_included?).with(:project).and_return(false)
        allow(Account.current).to receive(:features_included?).with(:default_category).and_return(true)
        allow(Account.current).to receive(:features_included?).with(:itil_modules).and_return(false)
      end

      it 'should not return PCR related labels' do
        response = CustomTranslate.generate_yml
        expect(response).not_to include('Minor', 'Standard', 'Emergency')
      end
    end
  end

  describe '#by_strategy' do
    context 'overrides cases' do
      shared_examples 'strategy_translation' do |mode, key, expected_result|
        before do
          I18n.backend.store_translations(:en, {
            existing_key: 'Default Translation',
            overrides: {
              msp: {
                existing_key: 'Overridden Translation'
              }
            }
          })

          it "returns translation for account_mode: #{mode}" do
            allow_any_instance_of(Account).to receive(:mode).and_return(mode)
            expect(described_class.by_strategy(key)).to eq(expected_result)
          end
        end
      end

      include_examples 'strategy_translation', 'msp', :existing_key, 'Overridden Translation' # when override exist
      include_examples 'strategy_translation', 'itsm', :existing_key, 'Default Translation' # when the override key does not exist but the default key exists
      include_examples 'strategy_translation', 'itsm', :non_existent_key, 'Translation missing: en.non_existent_key' # when neither the override key nor the default key exists
    end

    context 'when options are passed for plurality' do
      shared_examples 'plurality' do |mode, key, count, expected_result|
        before do
          I18n.backend.store_translations(:en, {
            plural_key: {
              one: 'Default Singular',
              other: 'Default Plural'
            },
            overrides: {
              msp: {
                plural_key: {
                  one: 'Overridden Singular',
                  other: 'Overridden Plural'
                }
              }
            }
          })
        end

        it 'applies options for plurality' do
          allow_any_instance_of(Account).to receive(:mode).and_return(mode)
          result = described_class.by_strategy(key, count: count)
          expect(result).to eq(expected_result)
        end
      end

      include_examples 'plurality', 'msp', :plural_key, 1, 'Overridden Singular'
      include_examples 'plurality', 'msp', :plural_key, 5, 'Overridden Plural'
      include_examples 'plurality', 'itsm', :plural_key, 1, 'Default Singular'
      include_examples 'plurality', 'itsm', :plural_key, 5, 'Default Plural'
    end

    context 'when options are passed for placeholders'  do
      shared_examples 'interpolation_with_options' do |mode, key, expected_result|
        before do
          I18n.backend.store_translations(:en, {
            key_with_options: 'Test for interpolation : %{count1}, %{count2}',
            overrides: {
              msp: {
                key_with_options: 'Test for interpolation with overrides: %{count1}, %{count2}',
              }
            }
          })
        end

        it "returns the expected interpolation for account mode: #{mode}" do
          allow_any_instance_of(Account).to receive(:mode).and_return(mode)
          result = described_class.by_strategy(key, count1: 1, count2: 2)
          expect(result).to eq(expected_result)
        end
      end

      context 'when key is present' do
        include_examples 'interpolation_with_options', 'msp', :key_with_options, 'Test for interpolation with overrides: 1, 2'
        include_examples 'interpolation_with_options', 'itsm', :key_with_options, 'Test for interpolation : 1, 2'
      end

      context 'when key is not present' do
        include_examples 'interpolation_with_options', 'msp', :invalid_key_with_options, 'Translation missing: en.invalid_key_with_options'
        include_examples 'interpolation_with_options', 'itsm', :invalid_key_with_options, 'Translation missing: en.invalid_key_with_options'
      end

      context 'with missing interpolation arguments' do
        it 'throws error' do
          expect do
            described_class.by_strategy(:key_with_options, invalid: 1)
          end.to raise_error(I18n::MissingInterpolationArgument)
        end
      end
    end

    context 'for pirate language' do
      shared_examples 'pirate_language' do |mode, key, expected_result|
        before do
          I18n.backend.store_translations(:en, {
            pirate_key: 'Pirate language test for %{{Incidents}}',
            overrides: {
              msp: {
                pirate_key: 'Pirate language test for %{{Incidents}} with strategy overrides'
              }
            }
          })
        end

        it "applies pirate language translation for account mode: #{mode}" do
          allow(Account.current).to receive(:pirate_language?).and_return(true)
          allow_any_instance_of(Account).to receive(:mode).and_return(mode)
          expect(described_class.by_strategy(key)).to eq(expected_result)
        end
      end

      context 'when key is present' do
        include_examples 'pirate_language', 'itsm', :pirate_key, 'Pirate language test for Incidents'
        include_examples 'pirate_language', 'msp', :pirate_key, 'Pirate language test for Incidents with strategy overrides'
      end

      context 'when key is not present' do
        include_examples 'pirate_language', 'itsm', :invalid_key_with_options, 'Translation missing: en.invalid_key_with_options'
        include_examples 'pirate_language', 'msp', :invalid_key_with_options, 'Translation missing: en.invalid_key_with_options'
      end
    end
  end
end
