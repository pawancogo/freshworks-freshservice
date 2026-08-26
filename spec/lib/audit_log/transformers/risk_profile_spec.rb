# frozen_string_literal: true

require 'spec_helper'

RSpec.describe AuditLog::Transformers::RiskProfile, type: :unit do
  let(:base_entry) do
    {
      action: 'update',
      timestamp: 1_700_000_000_000,
      actor: { id: '1', name: 'Agent', type: '0' },
      account_id: Account.current.id.to_s,
      object: { type: 'risk_profile', workspace_display_id: 2 },
      content: {
        type: 'risk_profile',
        properties: {
          name: 'Risk A',
          id: 42,
          workspace_display_id: 2
        },
        changes: {}
      }
    }
  end

  let(:equal_weights_config) do
    { type: RiskProfiles::Public::Constants::CONFIG_TYPE[:equal_weights] }
  end

  let(:manual_weights_config) do
    {
      type: RiskProfiles::Public::Constants::CONFIG_TYPE[:manual_weights],
      weightage_distribution: { priority: 50, impact: 50 }
    }
  end

  let(:transformer) { described_class.new(base_entry.deep_symbolize_keys) }

  before do
    ws = instance_double(Workspace, name: 'WS One')
    allow(Account.current.workspaces).to receive(:find_by).with(display_id: 1).and_return(ws)
    allow(Account.current.workspaces).to receive(:find_by).with(display_id: 2).and_return(ws)
    allow(Account.current).to receive(:change_planning_fields_from_cache).and_return([])
    allow(Account.current.risk_profiles).to receive(:find_by).with(id: 10).and_return(
      instance_double(RiskProfiles::RiskProfile, name: 'Parent RP')
    )
    allow(Account.current.risk_profiles).to receive(:find_by).with(id: 20).and_return(
      instance_double(RiskProfiles::RiskProfile, name: 'New Parent')
    )
  end

  describe '#transform_description' do
    context 'when action is invalid' do
      it 'returns no humanized lines' do
        entry = base_entry.merge(action: 'invalid')
        lines = described_class.new(entry.deep_symbolize_keys).transform_description.flatten
        expect(lines).to be_empty
      end
    end

    context 'when action is create' do
      let(:create_entry) do
        {
          action: 'create',
          timestamp: 1_700_000_000_000,
          actor: { id: '1', name: 'Agent', type: '0' },
          account_id: Account.current.id.to_s,
          object: { type: 'risk_profile', workspace_display_id: 2 },
          content: {
            type: 'risk_profile',
            properties: {
              name: 'New Risk Profile',
              id: 99,
              workspace_display_id: 2
            },
            changes: {
              description: [nil, 'Created description'],
              config: [nil, equal_weights_config],
              score_conditions: [nil, { field_conditions: {} }],
              status: [nil, 'active']
            }
          }
        }
      end

      it 'includes creation, description, assign-weights state, and profile status lines' do
        text = described_class.new(create_entry.deep_symbolize_keys).transform_description.flatten.join

        expect(text).to include('New Risk Profile')
        expect(text).to include('Created description')
        expect(text).to match(/active/i)
      end

      it 'includes the exact profile title in humanized audit output on create (Save and Publish)', testID: '61822174' do
        exact_title = 'Risk Profile Exact Title 61822174'
        entry = create_entry.deep_dup
        entry[:content][:properties][:name] = exact_title

        text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join

        expect(text).to include(exact_title)
      end

      it 'preserves a very long profile title in humanized audit output without truncation', testID: '61822197' do
        long_title = "#{'p' * 220}_tail"
        entry = create_entry.deep_dup
        entry[:content][:properties][:name] = long_title

        text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join

        expect(long_title.length).to be > 200
        expect(text).to include(long_title)
      end

      it 'includes manual weight lines when create uses manual_weights config', testID: '61822154' do
        entry = create_entry.deep_dup
        entry[:content][:changes][:config] = [nil, manual_weights_config]

        text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join

        expect(text).to include('New Risk Profile')
        expect(text).to include('Created description')
        expect(text).to match(/active/i)
        expect(text).to include(I18n.t('ticket_fields.form_fields.priority'))
        expect(text).to include(I18n.t('change_fields.fields.impact'))
        expect(text).to include('50')
      end

      it 'includes draft status, weights, and scoring rules on create (Save with draft)', testID: '61822145' do
        entry = create_entry.deep_dup
        entry[:content][:changes][:status] = [nil, 'draft']
        entry[:content][:changes][:config] = [nil, manual_weights_config]
        entry[:content][:changes][:score_conditions] = [nil, {
          field_conditions: {
            priority: {
              condition_groups: [
                { score: 7, conditions: [{ name: 'priority', operator: 'is', value: '1' }] }
              ]
            }
          }
        }]

        text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join

        expect(text).to include('New Risk Profile')
        expect(text).to match(/draft/i)
        expect(text).to include(I18n.t('ticket_fields.form_fields.priority'))
        expect(text).to include(I18n.t('change_fields.fields.impact'))
        expect(text).to include('50')
        expect(text).to include('7')
      end

      it 'includes active status, weights, and scoring rules on create (Save and Publish)', testID: '61822144' do
        entry = create_entry.deep_dup
        entry[:content][:changes][:status] = [nil, 'active']
        entry[:content][:changes][:config] = [nil, manual_weights_config]
        entry[:content][:changes][:score_conditions] = [nil, {
          field_conditions: {
            priority: {
              condition_groups: [
                { score: 7, conditions: [{ name: 'priority', operator: 'is', value: '1' }] }
              ]
            }
          }
        }]

        text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join

        expect(text).to include('New Risk Profile')
        expect(text).to match(/active/i)
        expect(text).to include(I18n.t('ticket_fields.form_fields.priority'))
        expect(text).to include(I18n.t('change_fields.fields.impact'))
        expect(text).to include('50')
        expect(text).to include('7')
      end

      it 'covers append_score_condition_detail_lines with rules and skips empty condition_groups', testID: %w[61822153 61822152] do
        entry = create_entry.deep_dup
        entry[:content][:changes][:score_conditions] = [nil, {
          field_conditions: {
            priority: {
              condition_groups: [
                { score: 5, conditions: [{ name: 'priority', operator: 'is', value: '1' }] }
              ]
            },
            impact: {
              condition_groups: [
                { score: 3, conditions: [{ name: 'impact', operator: 'is', value: '2' }] }
              ]
            },
            empty_field: { condition_groups: [] }
          }
        }]

        lines = described_class.new(entry.deep_symbolize_keys).transform_description.flatten
        expect(lines.join).to include(I18n.t('ticket_fields.form_fields.priority'))
        expect(lines.join).to include(I18n.t('change_fields.fields.impact'))
        expect(lines.join).to include('5')
        expect(lines.join).to include('3')
      end

      it 'parses string config and score_conditions through normalize_change_values' do
        entry = create_entry.deep_dup
        entry[:content][:changes][:config] = [
          nil,
          '{"type":2}'
        ]
        entry[:content][:changes][:score_conditions] = [
          nil,
          '{"field_conditions":{}}'
        ]

        text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join
        expect(text).to include('New Risk Profile')
      end
    end

    context 'when action is update' do
      it 'includes updation, title, description, config, score_conditions, and status when all are present' do
        old_score = {
          field_conditions: {}
        }
        new_score = {
          field_conditions: {
            priority: {
              condition_groups: [
                {
                  score: 10,
                  conditions: [
                    { name: 'priority', operator: 'is', value: '2', label: 'Medium' }
                  ]
                }
              ]
            }
          }
        }

        entry = base_entry.deep_dup
        entry[:content][:changes] = {
          name: %w[OldName NewName],
          description: %w[OldDesc NewDesc],
          config: [
            manual_weights_config.merge(weightage_distribution: { priority: 50, impact: 50 }),
            manual_weights_config.merge(weightage_distribution: { priority: 60, impact: 40 })
          ],
          score_conditions: [old_score, new_score],
          status: %w[draft active]
        }

        lines = described_class.new(entry.deep_symbolize_keys).transform_description.flatten
        text = lines.join

        expect(lines).not_to be_empty
        expect(text).to include('OldName')
        expect(text).to include('NewName')
        expect(text).to include('OldDesc')
        expect(text).to include('NewDesc')
        expect(text).to match(/active/i)
        expect(text).to include(I18n.t('ticket_fields.form_fields.priority'))
      end

      it 'covers description update without title change' do
        entry = base_entry.deep_dup
        entry[:content][:changes] = { description: %w[Was Now] }
        text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join
        expect(text).to include('Was').and include('Now')
      end

      it 'humanizes description as Modified when previous description is present' do
        entry = base_entry.deep_dup
        entry[:content][:changes] = { description: %w[OldVal NewVal] }
        text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join
        desc_label = I18n.t('audit_log.jolt_common.module.risk_profile.label.description')
        expected = I18n.t(
          'audit_log.jolt_common.description.update',
          field: desc_label,
          previous_val: 'OldVal',
          new_val: 'NewVal'
        )
        expect(text).to include(expected)
      end

      it 'humanizes description via set_description when previous value was blank' do
        entry = base_entry.deep_dup
        entry[:content][:changes] = { description: [nil, 'First body text'] }
        text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join
        desc_label = I18n.t('audit_log.jolt_common.module.risk_profile.label.description')
        expected = I18n.t(
          'audit_log.jolt_common.description.set_attribute_as_bold',
          attribute_name: desc_label,
          attribute_val: 'First body text'
        )
        expect(text).to include(expected)
      end

      it 'covers status-only update' do
        entry = base_entry.deep_dup
        entry[:content][:changes] = { status: %w[draft active] }
        text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join
        expect(text).to match(/active/i)
      end

      it 'distinguishes Active from Draft in audit details from profile status changes', testID: %w[61822218 61822147 61822146] do
        to_active = base_entry.deep_dup
        to_active[:content][:changes] = { status: %w[draft active] }
        expect(
          described_class.new(to_active.deep_symbolize_keys).transform_description.flatten.join
        ).to match(/Active/)

        to_draft = base_entry.deep_dup
        to_draft[:content][:changes] = { status: %w[active draft] }
        expect(
          described_class.new(to_draft.deep_symbolize_keys).transform_description.flatten.join
        ).to match(/Draft/)
      end

      it 'covers config flip equal to manual (enabled assign weights)' do
        entry = base_entry.deep_dup
        entry[:content][:changes] = {
          config: [equal_weights_config, manual_weights_config]
        }
        text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join
        expect(text).to be_present
      end

      it 'covers config flip manual to equal (disabled assign weights)' do
        entry = base_entry.deep_dup
        entry[:content][:changes] = {
          config: [manual_weights_config, equal_weights_config]
        }
        text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join
        expect(text).to be_present
      end

      it 'covers weight distribution added, removed, and updated keys', testID: %w[61822161 61822157 61822156 61822155] do
        entry = base_entry.deep_dup
        entry[:content][:changes] = {
          config: [
            {
              type: RiskProfiles::Public::Constants::CONFIG_TYPE[:manual_weights],
              weightage_distribution: { priority: 50, impact: 50 }
            },
            {
              type: RiskProfiles::Public::Constants::CONFIG_TYPE[:manual_weights],
              weightage_distribution: { priority: 60, risk: 40 }
            }
          ]
        }
        text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join
        expect(text).to include(I18n.t('ticket_fields.form_fields.priority'))
        expect(text).to include(I18n.t('change_fields.fields.risk'))
      end

      it 'records removal of all manual weight parameters when weightage distribution is emptied (Save and Publish)', testID: '61822194' do
        new_config = {
          type: RiskProfiles::Public::Constants::CONFIG_TYPE[:manual_weights],
          weightage_distribution: {}
        }
        entry = base_entry.deep_dup
        entry[:content][:changes] = {
          config: [manual_weights_config, new_config],
          status: %w[draft active]
        }
        text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join

        expect(text).to include(I18n.t('ticket_fields.form_fields.priority'))
        expect(text).to include(I18n.t('change_fields.fields.impact'))
      end

      it 'covers deleted scoring field (removed_scoring_rules_for_parameter)' do
        old_score = {
          field_conditions: {
            priority: {
              condition_groups: [
                { score: 1, conditions: [{ name: 'priority', operator: 'is', value: '1' }] }
              ]
            }
          }
        }
        new_score = { field_conditions: {} }
        entry = base_entry.deep_dup
        entry[:content][:changes] = { score_conditions: [old_score, new_score] }
        text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join
        expect(text).to include(I18n.t('ticket_fields.form_fields.priority'))
      end

      it 'records removal of all scoring parameters when every rule group is cleared (Save and Publish)', testID: '61822195' do
        old_score = {
          field_conditions: {
            priority: {
              condition_groups: [
                { score: 10, conditions: [{ name: 'priority', operator: 'is', value: '1' }] }
              ]
            },
            impact: {
              condition_groups: [
                { score: 5, conditions: [{ name: 'impact', operator: 'is', value: '2' }] }
              ]
            }
          }
        }
        new_score = { field_conditions: {} }
        entry = base_entry.deep_dup
        entry[:content][:changes] = {
          score_conditions: [old_score, new_score],
          status: %w[draft active]
        }
        text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join

        expect(text).to include(I18n.t('ticket_fields.form_fields.priority'))
        expect(text).to include(I18n.t('change_fields.fields.impact'))
      end

      it 'covers added, removed, and modified scoring conditions for the same parameter', testID: '61822160' do
        old_score = {
          field_conditions: {
            priority: {
              condition_groups: [
                {
                  score: 5,
                  conditions: [{ name: 'priority', operator: 'is', value: 'high' }]
                },
                {
                  score: 3,
                  conditions: [{ name: 'priority', operator: 'is_not', value: 'low' }]
                }
              ]
            }
          }
        }
        new_score = {
          field_conditions: {
            priority: {
              condition_groups: [
                {
                  score: 10,
                  conditions: [{ name: 'priority', operator: 'is', value: 'high' }]
                },
                {
                  score: 2,
                  conditions: [{ name: 'priority', operator: 'includes', value: 'med' }]
                }
              ]
            }
          }
        }
        entry = base_entry.deep_dup
        entry[:content][:changes] = { score_conditions: [old_score, new_score] }
        text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join
        expect(text).to include(I18n.t('ticket_fields.form_fields.priority'))
        expect(text).to include('5')
        expect(text).to include('10')
      end

      it 'shows removed scoring rules when one or more rules are deleted from an existing parameter (Save and Publish)', testID: '61822159' do
        old_score = {
          field_conditions: {
            priority: {
              condition_groups: [
                { score: 9, conditions: [{ name: 'priority', operator: 'is', value: 'keep_me' }] },
                { score: 37, conditions: [{ name: 'priority', operator: 'is', value: 'to_be_removed' }] }
              ]
            }
          }
        }
        new_score = {
          field_conditions: {
            priority: {
              condition_groups: [
                { score: 9, conditions: [{ name: 'priority', operator: 'is', value: 'keep_me' }] }
              ]
            }
          }
        }
        entry = base_entry.deep_dup
        entry[:content][:changes] = {
          score_conditions: [old_score, new_score],
          status: %w[draft active]
        }
        text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join

        expect(text).to include(I18n.t('ticket_fields.form_fields.priority'))
        expect(text).to include('To be removed')
        expect(text).to include('37')
      end

      it 'covers newly added scoring parameter block (added_scoring_rules_for_parameter on new field key)', testID: '61822158' do
        old_score = { field_conditions: {} }
        new_score = {
          field_conditions: {
            impact: {
              condition_groups: [
                { score: 4, conditions: [{ name: 'impact', operator: 'is', value: '2' }] }
              ]
            }
          }
        }
        entry = base_entry.deep_dup
        entry[:content][:changes] = { score_conditions: [old_score, new_score] }
        text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join
        expect(text).to include(I18n.t('change_fields.fields.impact'))
        expect(text).to include('4')
      end

      it 'covers else branches: unchanged weights, identical empty score groups, blank create description, normalize blank new JSON' do
        entry = base_entry.deep_dup
        entry[:content][:changes] = {
          config: [
            manual_weights_config.merge(weightage_distribution: { priority: 50, impact: 50 }),
            manual_weights_config.merge(weightage_distribution: { priority: 50, impact: 50 })
          ],
          score_conditions: [
            { field_conditions: { priority: { condition_groups: [] } } },
            { field_conditions: { priority: { condition_groups: [] } } }
          ]
        }
        update_text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join
        expect(update_text).to include('Risk A')

        create_entry = {
          action: 'create',
          timestamp: 1_700_000_000_000,
          actor: { id: '1', name: 'Agent', type: '0' },
          account_id: Account.current.id.to_s,
          object: { type: 'risk_profile', workspace_display_id: 2 },
          content: {
            type: 'risk_profile',
            properties: {
              name: 'No Desc Profile',
              id: 100,
              workspace_display_id: 2
            },
            changes: {
              description: [nil, nil],
              config: [nil, equal_weights_config],
              score_conditions: [nil, { field_conditions: {} }],
              status: [nil, 'active']
            }
          }
        }
        create_text = described_class.new(create_entry.deep_symbolize_keys).transform_description.flatten.join
        expect(create_text).to include('No Desc Profile')

        normalized = transformer.send(:normalize_change_values, {
          config: [nil, nil],
          score_conditions: [nil, nil]
        })
        expect(normalized[:config]).to eq([nil, nil])
        expect(normalized[:score_conditions]).to eq([nil, nil])
      end
    end

    context 'when action is destroy' do
      it 'includes the standard deletion line with the profile name', testID: %w[61822151 61822150] do
        entry = base_entry.deep_dup
        entry[:action] = 'destroy'

        lines = described_class.new(entry.deep_symbolize_keys).transform_description.flatten
        text = lines.join

        expect(text).to match(/deleted|Deleted/i)
        expect(text).to include('Risk A')
      end
    end
  end

  describe '#translated_label' do
    it 'returns empty string for blank key' do
      expect(transformer.send(:translated_label, nil)).to eq('')
      expect(transformer.send(:translated_label, '')).to eq('')
    end

    it 'returns I18n label for keys covered by BaseLevelAgreement translation keys' do
      label = transformer.send(:translated_label, :priority)
      expect(label).to eq(I18n.t('ticket_fields.form_fields.priority'))
    end

    it 'returns change field label when name matches a custom field' do
      cf = instance_double('Itil::ChangeField', label: 'My custom text', name: 'text_999')
      allow(Account.current).to receive(:change_fields_from_cache).and_return([cf])
      allow(Account.current).to receive(:change_nested_fields_from_cache).and_return([])

      expect(transformer.send(:translated_label, 'text_999')).to eq('My custom text')
    end

    it 'returns label for gf_ custom field resolved via prefered_ff_col' do
      cf = instance_double(Itil::ChangeField, label: 'GF label', prefered_ff_col: 'gf_field_x')
      allow(cf).to receive(:safe_send).with(:prefered_ff_col).and_return('gf_field_x')
      allow(Account.current).to receive(:change_fields_from_cache).and_return([cf])
      allow(Account.current).to receive(:change_nested_fields_from_cache).and_return([])

      expect(transformer.send(:translated_label, 'gf_field_x')).to eq('GF label')
    end

    it 'returns nested field label when name matches a nested field' do
      nf = instance_double('NestedField', name: 'nested_field_1', label: 'Nested Label')
      parent = instance_double('ChangeNestedField', nested_fields: [nf])
      allow(Account.current).to receive(:change_fields_from_cache).and_return([])
      allow(Account.current).to receive(:change_nested_fields_from_cache).and_return([parent])

      expect(transformer.send(:translated_label, 'nested_field_1')).to eq('Nested Label')
    end

    it 'returns planning field label from account change_planning_fields_from_cache when name matches' do
      planning = instance_double(Itil::ChangeAnalysisField, name: 'cfp_planning_test_field_1', label: 'Planning field label')
      allow(Account.current).to receive(:change_fields_from_cache).and_return([])
      allow(Account.current).to receive(:change_nested_fields_from_cache).and_return([])
      allow(Account.current).to receive(:change_planning_fields_from_cache).and_return([planning])

      expect(transformer.send(:translated_label, 'cfp_planning_test_field_1')).to eq('Planning field label')
    end

    it 'falls back to humanized name when field is not found' do
      allow(Account.current).to receive(:change_fields_from_cache).and_return([])
      allow(Account.current).to receive(:change_nested_fields_from_cache).and_return([])

      expect(transformer.send(:translated_label, 'unknown_field_x')).to eq('Unknown field x')
    end
  end

  describe '#get_translated_operator' do
    it 'returns empty string when operator is blank' do
      expect(transformer.send(:get_translated_operator, nil)).to eq('')
      expect(transformer.send(:get_translated_operator, '')).to eq('')
    end

    it 'resolves operators through Va constants' do
      expected_operator = Va::Constants.operator_list[:is_in_the_range].downcase
      expect(transformer.send(:get_translated_operator, 'is_in_the_range')).to eq(expected_operator)
    end

    it 'falls back date-range shorthand operator to between' do
      expect(transformer.send(:get_translated_operator, 'bt')).to eq(I18n.t('audit_log.jolt_common.module.risk_profile.operators.between'))
    end

    it 'humanizes unknown operators' do
      expect(transformer.send(:get_translated_operator, 'totally_unknown_op')).to eq('totally unknown op')
    end
  end

  describe 'private helpers (coverage)' do
    describe '#normalize_change_values' do
      it 'returns early when changes are blank' do
        expect(transformer.send(:normalize_change_values, {})).to eq({})
        expect(transformer.send(:normalize_change_values, nil)).to be_nil
      end
    end

    describe '#json_parse_value' do
      it 'returns original value on JSON parse error' do
        expect(transformer.send(:json_parse_value, 'not-json{')).to eq('not-json{')
      end
    end

    describe '#get_creation_model_changes' do
      it 'takes the new side of each change pair' do
        entry = base_entry.deep_dup
        entry[:content][:changes] = { name: [nil, 'Final'], status: [nil, 'draft'] }
        t = described_class.new(entry.deep_symbolize_keys)
        expect(t.send(:get_creation_model_changes)).to include(name: 'Final', status: 'draft')
      end
    end

    describe '#get_display_name_for_entry' do
      it 'prefers label when present' do
        e = { label: 'Label A', value: 'ignored' }
        expect(transformer.send(:get_display_name_for_entry, e)).to eq('Label A')
      end

      it 'joins array values' do
        e = { value: %w[a b] }
        expect(transformer.send(:get_display_name_for_entry, e)).to eq('a, b')
      end
    end

    describe '#condition_group_operator_score_hash' do
      it 'maps operator and display name to score' do
        groups = [
          { score: 7, conditions: [{ operator: 'is', value: 'x', name: 'priority' }] }
        ]
        h = transformer.send(:condition_group_operator_score_hash, groups)
        expect(h[%w[is x]]).to eq(7)
      end
    end

    describe '#manual_weights? and #account' do
      it 'detects manual config type' do
        expect(transformer.send(:manual_weights?, manual_weights_config)).to be true
        expect(transformer.send(:manual_weights?, equal_weights_config)).to be false
      end

      it 'memoizes account' do
        expect(transformer.send(:account)).to eq(Account.current)
        expect(transformer.send(:account)).to eq(Account.current)
      end
    end

    describe '#risk_profile_custom_field_for' do
      it 'matches gf_ fields on prefered_ff_col' do
        cf = instance_double(Itil::ChangeField)
        allow(cf).to receive(:safe_send).with(:prefered_ff_col).and_return('gf_field_1')
        allow(Account.current).to receive(:change_fields_from_cache).and_return([cf])
        expect(transformer.send(:risk_profile_custom_field_for, 'gf_field_1')).to eq(cf)
      end
    end

    describe '#risk_profile_nested_field_for' do
      it 'finds nested field by name' do
        nf = instance_double('NestedField', name: 'nested_field_1', label: 'N1')
        parent = instance_double('ChangeNestedField', nested_fields: [nf])
        allow(Account.current).to receive(:change_nested_fields_from_cache).and_return([parent])
        expect(transformer.send(:risk_profile_nested_field_for, 'nested_field_1')).to eq(nf)
      end
    end

    describe '#risk_profile_planning_field_for' do
      it 'finds planning field by name on account' do
        field = instance_double(Itil::ChangeAnalysisField, name: 'cfp_x', label: 'Planning')
        allow(Account.current).to receive(:change_planning_fields_from_cache).and_return([field])

        expect(transformer.send(:risk_profile_planning_field_for, 'cfp_x')).to eq(field)
      end
    end

    describe '#add_score_conditions_parameters' do
      it 'uses TransformerConstants::NONE when score is blank' do
        cg = {
          condition_groups: [
            { score: nil, conditions: [{ name: 'priority', operator: 'is', value: '1' }] }
          ]
        }
        lines = transformer.send(:add_score_conditions_parameters, :priority, cg)
        expect(lines.join).to include(AuditLog::Transformers::TransformerConstants::NONE)
      end
    end

    describe '#append_score_condition_detail_lines' do
      it 'skips fields that produce no condition lines' do
        humanized = []
        model_changes = {
          score_conditions: {
            field_conditions: {
              empty_param: { condition_groups: [] }
            }
          }
        }
        transformer.send(:append_score_condition_detail_lines, humanized, model_changes)
        expect(humanized).to be_empty
      end
    end
  end
end
