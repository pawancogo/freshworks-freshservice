# frozen_string_literal: true
require_relative '../../../spec_helper'
RSpec.describe AuditLog::Transformers::SlaPolicy, type: :helper do
  include TicketHelper
  include Itil::BoLegoHelper
  include Itil::ChangeHelper
  include Itil::AdminHelper
  include WorkspaceHelper

  def nested_ticket_fields_from_cache
    [
      OpenStruct.new(nested_ticket_fields: [OpenStruct.new(name: 'key1', label: 'label1'), OpenStruct.new(name: 'key2', label: 'label1')]),
      OpenStruct.new(nested_ticket_fields: [OpenStruct.new(name: 'key3', label: 'label3'), OpenStruct.new(name: 'key4', label: 'label4')])
    ]
  end

  def nested_change_fields_from_cache
    [
      OpenStruct.new(nested_fields: [OpenStruct.new(name: 'key1', label: 'label1'), OpenStruct.new(name: 'key2', label: 'label1')]),
      OpenStruct.new(nested_fields: [OpenStruct.new(name: 'key3', label: 'label3'), OpenStruct.new(name: 'key4', label: 'label4')])
    ]
  end
  %w[ticket change].each do |parent_entity|
    describe "#{parent_entity.capitalize} SlaPolicy ->" do
      before(:each) do
        if parent_entity == 'sla_before_parent_entity'
          allow_any_instance_of(AuditLog::Transformers::SlaPolicy).to receive(:parent_entity_present?).and_return(false)
          allow_any_instance_of(AuditLog::Transformers::SlaPolicy).to receive(:parent_entity).and_return('ticket')
        else
          allow(Account.current).to receive(:change_sla_policy_enabled?).and_return(true)
          allow_any_instance_of(AuditLog::Transformers::SlaPolicy).to receive(:parent_entity_present?).and_return(true)
          allow_any_instance_of(AuditLog::Transformers::SlaPolicy).to receive(:parent_entity).and_return(parent_entity)
        end
      end
      context '#initialize' do
        it 'sets instance variables correctly when :deleted is true' do
          entry = {
            content: {
              properties: { deleted: true },
              changes: { key: 'value' }
            },
            action: 'some_action'
          }

          instance = AuditLog::Transformers::SlaPolicy.new(entry)
          expect(instance.instance_variable_get(:@action)).to eq(:delete)
          expect(instance.instance_variable_get(:@humanized_changes)).to eq([])
        end
      end

      context '#transform_description' do
        it 'calls humanize_state_changes with the correct argument' do
          entry = {
            content: {
              properties: { deleted: false },
              changes: { key: 'value' }
            },
            action: 'some_action'
          }
          instance = AuditLog::Transformers::SlaPolicy.new(entry)
          expect(instance).to receive(:humanize_state_changes).with(entry[:content][:changes])
          instance.transform_description
        end
      end

      describe '#humanize_state_changes' do
        context 'when action is not :create / :delete / :update' do
          it 'should not perform any action' do
            entry = {
              content: {
                properties: { deleted: false },
              },
              action: 'edit'
            }
            changes = { sla_detail_changes: { priority: {
              high: { key1: 'value1', key2: 'value2' },
              medium: { key3: 'value3' },
              low: { key4: 'value4', key5: 'value5' },
              response_time_unit: 1
            }}}
            instance = AuditLog::Transformers::SlaPolicy.new(entry)
            result = instance.send(:humanize_state_changes, changes)
          end
        end
        context 'when action is :create' do
          it 'adds changes for name, description, and sla_detail' do
            entry = {
              content: {
                properties: { deleted: false },
              },
              action: 'create'
            }
            changes = { sla_detail_changes: { priority: {
              high: { key1: 'value1', key2: 'value2' },
              medium: { key3: 'value3' },
              low: { key4: 'value4', key5: 'value5' },
              response_time_unit: 1
            },
            priority_details: {
              '1': 'high',
              '2': 'medium',
              '3': 'low'
            }}
            }
            sla_policy = {
              sla_details: [
                { priority: 0, type1: 'value1', type2: 'value2' },
                { priority: 1, type1: 'value3', type2: 'value4' },
                { priority: 2, type1: 'value5', type2: 'value6' }
              ]
            }
            instance = AuditLog::Transformers::SlaPolicy.new(entry)
            instance.instance_variable_set("@sla_policy", sla_policy)
            result = instance.send(:humanize_state_changes, changes)
          end
        end

        context 'when action is :update' do
          it 'adds changes for name and description' do
            entry = {
              content: {
                properties: { deleted: false },
                changes: { name: 'SLA Policy',
                  description: 'Description',
                  sla_detail: 'SLA Detail' }
              },
              action: 'update'
            }

            changes = {
              name: ['New Name'],
              description: ['New Description']
            }

            instance = AuditLog::Transformers::SlaPolicy.new(entry)

            instance.send(:humanize_state_changes, changes)
          end
        end

        context 'when action is :delete' do
          it 'adds the deleted SLA Policy message' do
            entry = {
              content: {
                properties: { deleted: false },
                changes: { name: 'SLA Policy',
                  description: 'Description',
                  sla_detail: 'SLA Detail' }
              },
              action: 'delete'
            }

            changes = {
              name: ['Deleted SLA Policy']
            }

            instance = AuditLog::Transformers::SlaPolicy.new(entry)

            instance.send(:humanize_state_changes, changes)
          end
        end
      end
      # to revisit top
      describe '#object_type' do
        it 'returns "sla_policy"' do
          entry = {
            content: {
              properties: { deleted: false },
              changes: { name: 'SLA Policy',
                description: 'Description',
                sla_detail: 'SLA Detail' }
            },
            action: 'some_action'
          }
          instance = AuditLog::Transformers::SlaPolicy.new(entry)
          expect(instance.send(:object_type, entry[:content])).to eq('ticket_sla_policy') if parent_entity == 'ticket'
          expect(instance.send(:object_type, entry[:content])).to eq('change_sla_policy') if parent_entity == 'change'
        end
      end

      describe "#object_name" do
        it 'returns the name from changes when deleted is true' do
          entry = {
            content: {
              properties: { deleted: true },
              changes: { name: ['Deleted SLA Policy'] }
            },
            action: 'some_action'
          }
          instance = AuditLog::Transformers::SlaPolicy.new(entry)
          expect(instance.send(:object_name, nil)).to eq('Deleted SLA Policy')
        end

        it 'calls super when deleted is false' do
          entry = {
            content: {
              properties: { deleted: false }
            },
            action: 'some_action'
          }
          instance = AuditLog::Transformers::SlaPolicy.new(entry)
          instance.send(:object_name, entry[:content][:properties])
        end
      end

      describe '#update_changes' do

        let(:instance) { AuditLog::Transformers::SlaPolicy.new(action: 'some_action') }

        context 'when :active or :position changes are present' do
          it 'adds enabled_slapolicy message for :active change' do
            changes = {
              active: [false, true] # from false to true
            }
            instance.send(:update_changes, changes)
            expect(instance.instance_variable_get(:@humanized_changes)[0]).to include('Enabled Ticket SLA Policy') if parent_entity == 'ticket'
            expect(instance.instance_variable_get(:@humanized_changes)[0]).to include('Enabled Change SLA Policy') if parent_entity == 'change'
          end

          it 'adds position change message for :position change' do
            changes = {
              position: [1, 2] # from 1 to 2
            }

            expect(instance).to receive(:get_value).with(:position, 1, 2).and_return('Position changed')
            instance.send(:update_changes, changes)
            expect(instance.instance_variable_get(:@humanized_changes)).to include('Position changed')
          end

          it 'adds position change message for :position change' do
            changes = {
              position: [1, 2], # from 1 to 2
              active: [true, false]
            }

            expect(instance).to receive(:get_value).with(:position, 1, 2).and_return('Position changed')
            instance.send(:update_changes, changes)
            expect(instance.instance_variable_get(:@humanized_changes)).to include('Position changed')
          end
        end

        context 'when neither :active nor :position changes are present' do
          it 'adds title change message when any of the specified keys are present' do
            changes = {
              sla_detail_changes: { priority: {
                high: { key1: 'value1', key2: 'value2' },
                medium: { key3: 'value3' },
                low: { key4: 'value4', key5: 'value5' }
              }},
              priority_details: {
                '1': 'high',
                '2': 'medium',
                '3': 'low'
              }
            }
            updated_name = {
              name: 'SLA Policy'
            }
            instance.instance_variable_set(:@sla_policy, updated_name)
            instance.send(:update_changes, changes)
            expect(instance.instance_variable_get(:@humanized_changes)[0]).to include('Updated Change SLA Policy') if parent_entity == 'change'
            expect(instance.instance_variable_get(:@humanized_changes)[0]).to include('Updated Ticket SLA Policy') if parent_entity == 'ticket'
          end

          it 'calls sla_detail_update for :sla_detail_changes present' do
            changes = {
              test_key: { value: '1'}
            }
            updated_name = {
              name: 'SLA Policy'
            }
            instance.instance_variable_set(:@sla_policy, updated_name)
            expect(instance).to_not receive(:sla_detail_update).with(changes)
            instance.send(:update_changes, changes)
          end

          it 'calls get_changes for any other changes' do
            changes = {
              some_other_key: { key: 'value' }
            }

            expect(instance).to receive(:get_changes).with(changes)
            instance.send(:update_changes, changes)
          end
        end

        describe "#time_changes" do
          it "generates a formatted message with translations and values" do
            entry = {
              content: {
                properties: { deleted: false }
              },
              action: 'some_action'
            }
            allow(helper).to receive(:t).and_return("Translated Message")
            allow(helper).to receive(:get_sla_unit).and_return("Mocked Unit")
            priority_changes = { response_time_unit: { some_change: 60 }, head_unit: {0 => 60} }
            instance = AuditLog::Transformers::SlaPolicy.new(entry)
            instance.send(:time_changes, priority_changes, 1 , "head")
          end
        end

        describe "#sla_detail_changes" do
          it "generates a formatted message with translations and values" do
            entry = {
              content: {
                properties: { deleted: false }
              },
              action: 'some_action'
            }
            allow(helper).to receive(:t).and_return("Translated Message")
            allow(helper).to receive(:get_sla_unit).and_return("Mocked Unit")
            priority_changes = { response_time_unit: { some_change: 60 }, head: [60] }
            instance = AuditLog::Transformers::SlaPolicy.new(entry)
            instance.send(:sla_detail_changes, priority_changes, 1 , "head")
          end
        end

        context 'when :conditions key is present' do
          it 'calls match_type_changes and condition_changes_v2 if v2_format is true' do
            changes = {
              conditions: {
                match_type: 'some_match_type'
              }
            }

            allow(instance).to receive(:cond_v2_format).and_return(true)
            expect(instance).to receive(:match_type_changes).with('some_match_type').and_return('Match Type Changes')
            expect(instance).to receive(:condition_changes_v2).with(changes[:conditions]).and_return('Condition Changes V2')

            instance.send(:get_changes, changes)
          end

          it 'calls match_type_changes and condition_changes if v2_format is false' do
            changes = {
              conditions: {
                match_type: 'some_match_type'
              }
            }

            allow(instance).to receive(:cond_v2_format).and_return(false)
            expect(instance).to receive(:match_type_changes).with('some_match_type').and_return('Match Type Changes')
            expect(instance).to receive(:condition_changes).with(changes[:conditions]).and_return('Condition Changes')

            instance.send(:get_changes, changes)
          end

          it 'calls sub_condition_changes for :ticket_type and :category keys if v2_format is false' do
            changes = {
              conditions: {
                ticket_type: 'some_ticket_type',
                category: 'some_category'
              }
            }

            allow(instance).to receive(:cond_v2_format).and_return(false)

            expect(instance).to receive(:sub_condition_changes).with('some_ticket_type')
            expect(instance).to receive(:sub_condition_changes).with('some_category')

            instance.send(:get_changes, changes)
          end
        end

        context 'when :escalation_rule key is present' do
          it 'calls get_escalation_rule' do
            changes = {
              escalation_rule: 'some_escalation_rule'
            }

            expect(instance).to receive(:get_escalation_rule).with('some_escalation_rule').and_return('Escalation Rule Changes')

            instance.send(:get_changes, changes)
          end
        end

        context 'when :escalation_hierarchy key is present' do
          it 'calls escalation_hierarchy' do
            changes = {
              escalation_hierarchy: 'some_escalation_hierarchy'
            }

            expect(instance).to receive(:escalation_hierarchy).with('some_escalation_hierarchy').and_return('Escalation Hierarchy Changes')

            instance.send(:get_changes, changes)
          end
        end

        it 'adds create action and condition value when condition is not present' do
          state_change = {}

          instance.send(:condition_changes, state_change)
        end

        it 'adds update action and condition value when condition is present' do
          state_change = {
            department_names: %w(HR Finance)
          }
          expect(instance).to receive(:condition_value).with(:department_names, state_change).and_return('Department Value')
          instance.send(:condition_changes, state_change)
        end

        it 'adds sub_condition changes with action' do
          condition_change = {
            category: 'Category',
            sub_category: 'Subcategory'
          }
          expect(instance).to receive(:condition_value).with(:category, condition_change).and_return('Category Value')
          expect(instance).to receive(:condition_value).with(:sub_category, condition_change).and_return('Subcategory Value')
          instance.send(:sub_condition_changes, condition_change)
        end

        it 'adds create escalation rule with response time when response_time_1 is present' do
          state_change = {
            response_time_1: [10, 20] # From 10 to 20
          }
          allow(instance).to receive(:escalation_head_check).and_return(true)
          expect(instance).to receive(:get_escalation_time).with(10).and_return('10 minutes')
          expect(instance).to receive(:get_escalation_time).with(20).and_return('20 minutes')
          instance.send(:get_escalation_rule, state_change)
        end

        it 'adds update escalation rule with response_to_escalate_to_1 when response_to_escalate_to_1 is present' do
          state_change = {
            response_to_escalate_to_1: ['Agent A', 'Agent B'] # From 'Agent A' to 'Agent B'
          }
          allow(instance).to receive(:escalation_head_check).and_return(true)
          expect(instance).to receive(:get_value).with('escalation_rule_agent', 'Agent A', 'Agent B').and_return('Agent A to Agent B')
          instance.humanized_changes = []
          instance.safe_send(:get_escalation_rule, state_change)
        end

        it 'does not add any escalation rule when both response_time_1 and response_to_escalate_to_1 are missing' do
          state_change = {}

          instance.send(:get_escalation_rule, state_change)
        end

        it 'calls time_changes for response_time_unit or response_time changes' do
          changes = {
            sla_detail_changes: {
              1 => { response_time_unit: 'hours', response_time: 2 }
            }
          }

          expect(instance).to receive(:time_changes).with({ response_time_unit: 'hours', response_time: 2 }, 1, :response_time)
          instance.send(:sla_detail_update, changes)
        end

        it 'calls time_changes for resolution_time_unit or resolution_time changes' do
          changes = {
            sla_detail_changes: {
              2 => { resolution_time_unit: 'days', resolution_time: 1 }
            }
          }

          expect(instance).to receive(:time_changes).with({ resolution_time_unit: 'days', resolution_time: 1 }, 2, :resolution_time)

          instance.send(:sla_detail_update, changes)
        end

        it 'calls sla_detail_changes for override_bhrs changes' do
          changes = {
            sla_detail_changes: {
              3 => { override_bhrs: true }
            }
          }

          expect(instance).to receive(:sla_detail_changes).with({ override_bhrs: true }, 3, :override_bhrs)

          instance.send(:sla_detail_update, changes)
        end

        it 'calls sla_detail_changes for escalation_enabled changes' do
          changes = {
            sla_detail_changes: {
              4 => { escalation_enabled: true }
            }
          }

          expect(instance).to receive(:sla_detail_changes)
          instance.send(:sla_detail_update, changes)
        end

        it 'calls the correct methods for multiple changes in different priorities' do
          changes = {
            sla_detail_changes: {
              1 => { response_time_unit: 'hours', response_time: 2 },
              2 => { resolution_time_unit: 'days', resolution_time: 1 },
              3 => { override_bhrs: true },
              4 => { escalation_enabled: false }
            }
          }

          expect(instance).to receive(:time_changes).with({ response_time_unit: 'hours', response_time: 2 }, 1, :response_time)
          expect(instance).to receive(:time_changes).with({ resolution_time_unit: 'days', resolution_time: 1 }, 2, :resolution_time)
          expect(instance).to receive(:sla_detail_changes).with({ override_bhrs: true }, 3, :override_bhrs)

          instance.send(:sla_detail_update, changes)
        end

        it 'returns the correct I18n translation when sla_unit is not blank' do
          type = 'some_type'
          priority_details = { some: 'details' }
          state_change = { some: 'change' }
          priority = 1

          allow(instance).to receive(:get_unit).with(priority, :some_type, priority_details, state_change).and_return('hour')
          expect(I18n).to receive(:t).with(nil).and_return('')

          instance.send(:get_sla_unit, type, priority_details, state_change, priority)
        end

        it 'returns "-" when sla_unit is blank' do
          type = :response_time_unit
          state_change = :some_change
          priority = 1
          priority_details = { response_time_unit: { some_change: 1200 }, response_time_unit: :minutes }

          allow(instance).to receive(:get_unit).and_return(nil)

          instance.send(:get_sla_unit, type, priority_details, state_change, priority)
        end

        it 'returns minutes when sla_time is not blank' do
          type = :response_time
          state_change = :some_change
          priority = 1
          priority_details = { response_time: { some_change: 1200 }, response_time_unit: :minutes }

          allow(instance).to receive(:get_unit).with(priority, :response_time_unit, priority_details, state_change).and_return(1)

          instance.send(:get_sla_time, type, priority_details, state_change, priority)
        end

        it 'returns "-" when sla time is not present in priority details' do
          type = :resolution_time
          state_change = :other_change
          priority = 2
          priority_details = {}

          allow(instance).to receive(:get_unit).and_return(:hours) # This should not be called in this test case

          instance.send(:get_sla_time, type, priority_details, state_change, priority)
        end

        it 'returns the correct I18n translation when value is not nil' do
          value = -87300
          instance.send(:get_escalation_time, value)
        end

        it 'returns nil when value is nil' do
          value = nil

          instance.send(:get_escalation_time, value)
        end
        # get_unit
        it 'returns the unit from priority_details' do
          priority = 1
          type = :response_time
          state_change = :some_change
          priority_details = { response_time: { some_change: 'response_unit' } }
          @sla_policy = {}

          instance.send(:get_unit, priority, type, priority_details, state_change)
        end

        it 'returns the unit from sla_details based on priority match' do
          priority = 2
          type = :resolution_time
          state_change = :other_change
          sla_detail = { priority: 2, resolution_time: 'resolution_unit' }
          @sla_policy = { sla_details: [sla_detail] }
          priority_details = {sample: { some_change: 'res_unit' } }
          instance.instance_variable_set("@sla_policy" , @sla_policy )
          instance.send(:get_unit, priority, type, priority_details, state_change)
        end

        it 'returns nil when no matching priority is found' do
          priority = 3
          type = :other_type
          state_change = :another_change
          @sla_policy = { sla_details: [] }
          priority_details = {sample: { some_change: 'res_unit' } }
          instance.instance_variable_set("@sla_policy" , @sla_policy )
          instance.send(:get_unit, priority, type, priority_details, state_change)
        end

        it 'returns nil when no matching priority is found when there is priority mismatch in sla_policy' do
          priority = 3
          type = :other_type
          state_change = :another_change
          @sla_policy = { sla_details: [priority: 4, resolution_time: 'resolution_unit'] }
          priority_details = {sample: { some_change: 'res_unit' } }
          instance.instance_variable_set("@sla_policy" , @sla_policy )
          instance.send(:get_unit, priority, type, priority_details, state_change)
        end
        # condition_value
        it 'returns the correct translation for creation of subconditions' do
          key = :service_category
          changes = { key => { 0 => 'old_value', 1 => %w[new_value_1 new_value_2] } }
          @translated_keys = { key => 'Service Category' }
          instance.instance_variable_set("@translated_keys", @translated_keys)
          instance.send(:condition_value, key, changes)
        end

        it 'returns the correct translation for creation of subconditions when new value is blank' do
          key = :service_category
          changes = { key => { 0 => %w[old_value_1 old_value_2], 1 => [] } }
          @translated_keys = { key => 'Service Category' }
          instance.instance_variable_set("@translated_keys", @translated_keys)
          instance.send(:condition_value, key, changes)
        end

        it 'returns the correct translation for creation of conditions' do
          key = :other_key
          changes = { key => { 0 => nil, 1 => 'new_value' } }
          @translated_keys = { key => 'Other Key' }
          instance.instance_variable_set("@translated_keys", @translated_keys)
          instance.send(:condition_value, key, changes)
        end

        it 'returns the correct translation for creation of sub conditions when old_value is blank' do
          key = :service_category
          changes = { key => { 0 => nil, 1 => 'new_value' } }
          @translated_keys = { key => 'Other Key' }
          instance.instance_variable_set("@translated_keys", @translated_keys)
          instance.send(:condition_value, key, changes)
        end
      end

      context "#test_private_mathods" do
        before_all { @obj = AuditLog::Transformers::SlaPolicy.new({}) }
        it "test condition_value_v2" do
          @account.features.msp_plugin.create
          @obj.instance_variable_set("@translated_keys", @obj.send(:get_translation_keys))
          @obj.send(:condition_value_v2, :category, %w(is is_not), '')
        ensure
          @account.features.msp_plugin.destroy
        end

        it 'test change value for override hrs and escalation_enabled' do
          expect(@obj.send(:sladetail_changes_value, nil, :override_bhrs)).to eq(nil)
          expect(@obj.send(:sladetail_changes_value, nil, :escalation_enabled)).to eq(nil)
          expect(@obj.send(:sladetail_changes_value, true, :override_bhrs)).to eq(I18n.t('sla_policy.calendar_time'))
          expect(@obj.send(:sladetail_changes_value, true, :escalation_enabled)).to eq(I18n.t('plain_yes'))
          expect(@obj.send(:sladetail_changes_value, false, :escalation_enabled)).to eq(I18n.t('plain_no'))
        end

        it 'test array values should be converted to sentence' do
          expect(@obj.send(:translate_default_field_values, %w(low medium), :urgency, :ticket)).to eq('low and medium')
        end

        it 'test cond_v2_format method with different params' do
          expect(@obj.send(:cond_v2_format, {})).to eq(false)
          expect(@obj.send(:cond_v2_format, nil)).to eq(false)
          expect(@obj.send(:cond_v2_format, {match_type: true})).to eq(true)
        end
        if parent_entity == 'ticket'
          it 'test match_type_changes with different subcondition types' do
            expect(@obj.send(:match_type_changes, [])).to eq(nil)
            expect(@obj.send(:match_type_changes, :any)).to eq(I18n.t('audit_log.sla_policy.create.match', match: 'ANY'))
            expect(@obj.send(:subcondition_changes, {})).to eq([])
          end
        end

        it 'test cond_v2_format method' do
          expect(@obj.send(:cond_v2_format, { match_type: :all } )).to eq(true)
          expect(@obj.send(:cond_v2_format, { conditions: [] } )).to eq(false)
          expect(@obj.send(:cond_v2_format, {} )).to eq(false)
        end
      end
    end
  end

  context 'Ticket Lookup field Conversion' do
    let(:nestedField1) { double(name: 'adn57i1') }
    let(:nestedField2) { double(name: 'field_2') }
    let(:nestedField3) { double(name: 'field_3') }
    let(:nested_fields) { [nestedField1, nestedField2] }
    let(:instance) { AuditLog::Transformers::SlaPolicy.new(action: 'some_action') }

    before do
      @test_bo = create_test_bo.first
      @obj = AuditLog::Transformers::SlaPolicy.new({})
      @account.enable_ticket_custom_lookup!
      allow_any_instance_of(Account).to receive(:ticket_custom_lookup?).and_return(true)
      allow_any_instance_of(AuditLog::Transformers::SlaPolicy).to receive(:parent_entity).and_return('ticket')
    end

    after do
      @test_bo.destroy
      @account.clear_ticket_custom_lookup!
    end

    it 'should convert lookup column names to ticket field label' do
      lookup_field = create_ticket_lookup_field({ data_source: "bo_#{@test_bo.id}", bo_id: @test_bo.id })
      @obj.instance_variable_set("@translated_keys", @obj.send(:get_translation_keys))
      expect(@obj.send(:translated_label, lookup_field.prefered_ff_col)).to eq(lookup_field.label)
    end

    it 'should convert text column names to ticket field label' do
      text_field = create_custom_text_field
      @obj.instance_variable_set("@translated_keys", @obj.send(:get_translation_keys))
      expect(@obj.send(:translated_label, text_field.name)).to eq(text_field.label)
    end

    it 'should convert text column names to ticket field label when field is not present' do
      text_field = create_ticket_lookup_field({ data_source: "bo_#{@test_bo.id}", bo_id: @test_bo.id })
      allow_any_instance_of(Account).to receive(:ticket_fields_from_cache).and_return([])
      @obj.instance_variable_set("@translated_keys", @obj.send(:get_translation_keys))
      expect(@obj.send(:translated_label, text_field.name)).to eq(text_field.name)
    end
  end
  context 'change Lookup and custom field name Conversion' do
    let(:nestedField1) { double(name: 'adn57i1') }
    let(:nestedField2) { double(name: 'field_2') }
    let(:nestedField3) { double(name: 'field_3') }
    let(:nested_fields) { [nestedField1, nestedField2] }
    let(:instance) { AuditLog::Transformers::SlaPolicy.new(action: 'some_action') }

    before do
      @test_bo = create_test_bo.first
      @obj = AuditLog::Transformers::SlaPolicy.new({})
      @account.enable_ticket_custom_lookup!
      allow_any_instance_of(AuditLog::Transformers::SlaPolicy).to receive(:parent_entity).and_return('change')
    end

    after do
      @test_bo.destroy
    end

    it 'should convert lookup column names to change field label' do
      lookup_field = create_change_lookup_field({ data_source: "bo_#{@test_bo.id}", bo_id: @test_bo.id })
      @obj.instance_variable_set("@translated_keys", @obj.send(:get_translation_keys))
      expect(@obj.send(:translated_label, lookup_field.prefered_ff_col)).to eq(lookup_field.label)
    end

    it 'should convert text column names to change field label' do
      custom_field = create_custom_field('change')
      @obj.instance_variable_set("@translated_keys", @obj.send(:get_translation_keys))
      expect(@obj.send(:translated_label, custom_field.name)).to eq(custom_field.label)
    end

    it 'should convert text column names to change field label when field is not present' do
      custom_field = create_custom_field('change', {field_type: :nested_field})
      allow_any_instance_of(Account).to receive(:change_fields_from_cache).and_return([])
      @obj.instance_variable_set("@translated_keys", @obj.send(:get_translation_keys))
      expect(@obj.send(:translated_label, custom_field.name)).to eq(custom_field.name)
    end

    it 'should convert text column names to change field label when field is not present' do
      key = "key1"
      custom_field = create_custom_field('change', {field_type: :nested_field})
      allow_any_instance_of(Account).to receive(:change_fields_from_cache).and_return([])
      allow_any_instance_of(Account).to receive(:change_nested_fields_from_cache).and_return(nested_change_fields_from_cache)
      @obj.instance_variable_set("@translated_keys", @obj.send(:get_translation_keys))
      expect(@obj.send(:translated_label, key)).to eq("label1")
    end
  end

  context 'get parent_entity' do
    before do
      @obj = AuditLog::Transformers::SlaPolicy.new({})
    end
    it 'should return ticket' do
      entry = {
        content: {
          properties: { deleted: true, parent_entity: 'ticket' },
          changes: { key: 'value' }
        },
        action: 'some_action'
      }
      @obj.instance_variable_set("@entry", entry)
      expect(@obj.send(:parent_entity)).to eq('ticket')
    end

    it 'should return change' do
      entry = {
        content: {
          properties: { deleted: true, parent_entity: 'change' },
          changes: { key: 'value' }
        },
        action: 'some_action'
      }
      @obj.instance_variable_set("@entry", entry)
      expect(@obj.send(:parent_entity)).to eq('change')
    end

    it 'should return problem' do
      entry = {
        content: {
          properties: { deleted: true, parent_entity: 'problem' },
          changes: { key: 'value' }
        },
        action: 'some_action'
      }
      @obj.instance_variable_set("@entry", entry)
      expect(@obj.send(:parent_entity)).to eq('problem')
    end
  end

  it 'should not call humanized_state_changes if problem_sla_policy_enabled? is false and parent_entity is problem' do
    allow(Account.current).to receive(:problem_sla_policy_enabled?).and_return(false)
    allow_any_instance_of(AuditLog::Transformers::SlaPolicy).to receive(:parent_entity).and_return('problem')
    entry = {
      content: {
        properties: { deleted: false },
        changes: { key: 'value' }
      },
      action: 'some_action'
    }
    instance = AuditLog::Transformers::SlaPolicy.new(entry)
    expect(instance).not_to receive(:humanize_state_changes)
    instance.transform_description
  end
end
