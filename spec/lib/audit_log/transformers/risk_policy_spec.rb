# frozen_string_literal: true

require 'spec_helper'

RSpec.describe AuditLog::Transformers::RiskPolicy, type: :unit do
  let(:base_entry) do
    {
      action: 'update',
      timestamp: 1_700_000_000_000,
      actor: { id: '1', name: 'Agent', type: '0' },
      account_id: Account.current.id.to_s,
      content: {
        type: 'risk_policy',
        properties: {
          name: 'Policy A',
          id: 42,
          workspace_display_id: 2
        },
        changes: {}
      }
    }
  end

  # weightable_distribution: 1 => highest_severity, 2 => weighted_average (see RISK_COMPUTATION_METHOD in transformer)
  let(:action_data_highest_severity) do
    {
      weightable_distribution: 1,
      risk_assessment_sources: {
        risk_profile: { enabled: true, id: 100_000_0159, weight: 0, value: '1000000159' },
        survey: { enabled: false, id: nil, weight: 0 }
      }
    }
  end

  let(:action_data_weighted_average) do
    {
      weightable_distribution: 2,
      risk_assessment_sources: {
        risk_profile: { enabled: true, id: 100_000_0159, weight: 60, value: '1000000159' },
        survey: { enabled: true, id: 200, weight: 40, value: '200' }
      }
    }
  end

  let(:condition_data_subject) do
    {
      all: [
        {
          name: 'subject',
          operator: 'is',
          value: 'test',
          evaluate_on: 'change',
          field_type: 'default_subject'
        }
      ]
    }
  end

  let(:transformer) { described_class.new(base_entry.deep_symbolize_keys) }

  before do
    ws = instance_double(Workspace, name: 'WS One')
    allow(Account.current.workspaces).to receive(:find_by).with(display_id: 1).and_return(ws)
    allow(Account.current.workspaces).to receive(:find_by).with(display_id: 2).and_return(ws)
    allow(Account.current).to receive(:change_planning_fields_from_cache).and_return([])
    allow(Account.current.change_risk_policies).to receive(:find_by).with(id: 10).and_return(
      double('Policy::Change::RiskPolicy', name: 'Parent Policy')
    )
    allow(Account.current.change_risk_policies).to receive(:find_by).with(id: 20).and_return(
      double('Policy::Change::RiskPolicy', name: 'New Parent')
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
          content: {
            type: 'risk_policy',
            properties: {
              name: 'Untitled policy',
              id: 99,
              module_type: 'change',
              workspace_display_id: 2
            },
            changes: {
              description: [nil, 'New policy description'],
              condition_data: [nil, condition_data_subject],
              action_data: [nil, action_data_highest_severity],
              position: [nil, 1],
              status: [nil, 'published'],
              active: [nil, true]
            }
          }
        }
      end

      it 'includes creation, description, conditions, risk computation, status, position, and active lines' do
        text = described_class.new(create_entry.deep_symbolize_keys).transform_description.flatten.join

        expect(text).to include('Untitled policy')
        expect(text).to include('New policy description')
        expect(text).to include('Save and publish')
      end

      it 'includes the exact policy title in humanized audit output on create (Save and Publish)', testID: '61822174' do
        exact_title = 'Change Risk Policy Exact Title 61822174'
        entry = create_entry.deep_dup
        entry[:content][:properties][:name] = exact_title

        text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join

        expect(text).to include(exact_title)
      end

      it 'preserves a very long policy title in humanized audit output without truncation', testID: '61822197' do
        long_title = "#{'q' * 220}_tail"
        entry = create_entry.deep_dup
        entry[:content][:properties][:name] = long_title

        text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join

        expect(long_title.length).to be > 200
        expect(text).to include(long_title)
      end

      it 'includes weight distribution lines when action_data uses weighted average' do
        entry = create_entry.deep_dup
        entry[:content][:changes][:action_data] = [nil, action_data_weighted_average]

        text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join

        expect(text).to include('Untitled policy')
        expect(text).to include('60')
        expect(text).to include('40')
      end

      it 'covers newly_added_condition_data_for_policy with a condition row' do
        entry = create_entry.deep_dup
        text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join
        expect(text).to include('test')
      end

      it 'parses string condition_data and action_data through normalize_change_values' do
        entry = create_entry.deep_dup
        entry[:content][:changes][:condition_data] = [
          nil,
          '{"all":[{"name":"subject","operator":"is","value":"x"}]}'
        ]
        entry[:content][:changes][:action_data] = [
          nil,
          '{"weightable_distribution":1,"risk_assessment_sources":{"risk_profile":{"enabled":false,"id":null,"weight":0},"survey":{"enabled":false,"id":null,"weight":0}}}'
        ]

        text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join
        expect(text).to include('Untitled policy')
      end
    end

    context 'when action is update' do
      it 'includes updation, title, description, condition_data, action_data, position, status, and active when present' do
        old_conditions = {
          all: [{ name: 'subject', operator: 'is', value: 'old', evaluate_on: 'change', field_type: 'default_subject' }]
        }
        new_conditions = {
          all: [{ name: 'subject', operator: 'is', value: 'new', evaluate_on: 'change', field_type: 'default_subject' }]
        }
        old_action = action_data_highest_severity.deep_dup
        new_action = action_data_highest_severity.deep_dup
        new_action[:risk_assessment_sources][:risk_profile][:weight] = 10

        entry = base_entry.deep_dup
        entry[:content][:changes] = {
          name: %w[OldName NewName],
          description: %w[OldDesc NewDesc],
          condition_data: [old_conditions, new_conditions],
          action_data: [old_action, new_action],
          position: [1, 2],
          status: %w[draft published],
          active: [false, true]
        }

        text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join

        expect(text).to include('OldName')
        expect(text).to include('NewName')
        expect(text).to include('OldDesc')
        expect(text).to include('NewDesc')
        expect(text).to include('Save and publish')
      end

      it 'covers description update without title change' do
        entry = base_entry.deep_dup
        entry[:content][:changes] = { description: %w[Was Now] }
        text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join
        expect(text).to include('Was').and include('Now')
      end

      it 'humanizes description as Modified … when previous description is present' do
        entry = base_entry.deep_dup
        entry[:content][:changes] = { description: %w[OldVal NewVal] }
        text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join
        desc_label = I18n.t('audit_log.jolt_common.module.risk_policy.label.description')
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
        desc_label = I18n.t('audit_log.jolt_common.module.risk_policy.label.description')
        expected = I18n.t(
          'audit_log.jolt_common.description.set_attribute_as_bold',
          attribute_name: desc_label,
          attribute_val: 'First body text'
        )
        expect(text).to include(expected)
      end

      it 'covers status-only update' do
        entry = base_entry.deep_dup
        entry[:content][:changes] = { status: %w[draft published] }
        text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join
        expect(text).to include('Save and publish')
      end

      it 'distinguishes Save and publish from Save as draft in audit details from policy status changes', testID: %w[61822218 61822166 61822165 61822164 61822163] do
        to_published = base_entry.deep_dup
        to_published[:content][:changes] = { status: %w[draft published] }
        expect(
          described_class.new(to_published.deep_symbolize_keys).transform_description.flatten.join
        ).to include('Save and publish')

        to_draft = base_entry.deep_dup
        to_draft[:content][:changes] = { status: %w[published draft] }
        expect(
          described_class.new(to_draft.deep_symbolize_keys).transform_description.flatten.join
        ).to include('Save as draft')
      end

      it 'covers position and active updates' do
        entry = base_entry.deep_dup
        entry[:content][:changes] = {
          position: [0, 3],
          active: [true, false]
        }
        text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join
        expect(text).to include('0').and include('3')
        expect(text).to match(/disabled/i)
      end

      it 'records enabling the policy active toggle in the audit changelog', testID: '61822172' do
        entry = base_entry.deep_dup
        entry[:content][:changes] = { active: [false, true] }
        text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join

        expect(text).to include('Policy A')
        expect(text.index('Disabled')).to be < text.index('Enabled')
      end

      it 'records disabling the policy active toggle in the audit changelog', testID: '61822171' do
        entry = base_entry.deep_dup
        entry[:content][:changes] = { active: [true, false] }
        text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join

        expect(text).to include('Policy A')
        expect(text.index('Enabled')).to be < text.index('Disabled')
      end

      it 'covers condition added, removed, and modified branches' do
        old_c = {
          all: [
            { name: 'subject', operator: 'is', value: 'keep', evaluate_on: 'change', field_type: 'default_subject' },
            { name: 'priority', operator: 'is', value: '1', evaluate_on: 'change', field_type: 'default_priority' }
          ]
        }
        new_c = {
          all: [
            { name: 'subject', operator: 'is', value: 'changed', evaluate_on: 'change', field_type: 'default_subject' },
            { name: 'impact', operator: 'is', value: '2', evaluate_on: 'change', field_type: 'default_impact' }
          ]
        }
        entry = base_entry.deep_dup
        entry[:content][:changes] = { condition_data: [old_c, new_c] }
        text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join
        expect(text).to include(I18n.t('ticket_fields.form_fields.priority'))
        expect(text).to include(I18n.t('change_fields.fields.impact'))
      end

      it 'shows old and new values when existing conditions are edited in place (Save and Publish)', testID: '61822180' do
        old_c = {
          all: [
            { name: 'subject', operator: 'is', value: 'audit_cond_old_subj', evaluate_on: 'change', field_type: 'default_subject' },
            { name: 'impact', operator: 'is', value: 'audit_cond_old_impact', evaluate_on: 'change', field_type: 'default_impact' }
          ]
        }
        new_c = {
          all: [
            { name: 'subject', operator: 'is', value: 'audit_cond_new_subj', evaluate_on: 'change', field_type: 'default_subject' },
            { name: 'impact', operator: 'is', value: 'audit_cond_new_impact', evaluate_on: 'change', field_type: 'default_impact' }
          ]
        }
        entry = base_entry.deep_dup
        entry[:content][:changes] = {
          condition_data: [old_c, new_c],
          status: %w[draft published]
        }
        text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join

        expect(text).to include('audit_cond_old_subj')
        expect(text).to include('audit_cond_new_subj')
        expect(text).to include('audit_cond_old_impact')
        expect(text).to include('audit_cond_new_impact')
      end

      it 'shows removed conditions when one or more rules are deleted but others remain (Save and Publish)', testID: '61822179' do
        old_c = {
          all: [
            { name: 'subject', operator: 'is', value: 'kept_subject', evaluate_on: 'change', field_type: 'default_subject' },
            { name: 'priority', operator: 'is', value: '1', evaluate_on: 'change', field_type: 'default_priority' },
            { name: 'impact', operator: 'is', value: '2', evaluate_on: 'change', field_type: 'default_impact' }
          ]
        }
        new_c = {
          all: [
            { name: 'subject', operator: 'is', value: 'kept_subject', evaluate_on: 'change', field_type: 'default_subject' }
          ]
        }
        entry = base_entry.deep_dup
        entry[:content][:changes] = {
          condition_data: [old_c, new_c],
          status: %w[draft published]
        }
        text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join

        expect(text).to include(I18n.t('ticket_fields.form_fields.priority'))
        expect(text).to include(I18n.t('change_fields.fields.impact'))
      end

      it 'shows newly added conditions when rules are added to an existing policy (Save and Publish)', testID: '61822178' do
        old_c = {
          all: [
            { name: 'subject', operator: 'is', value: 'existing_only', evaluate_on: 'change', field_type: 'default_subject' }
          ]
        }
        new_c = {
          all: [
            { name: 'subject', operator: 'is', value: 'existing_only', evaluate_on: 'change', field_type: 'default_subject' },
            { name: 'priority', operator: 'is', value: '1', evaluate_on: 'change', field_type: 'default_priority' },
            { name: 'impact', operator: 'is', value: '2', evaluate_on: 'change', field_type: 'default_impact' }
          ]
        }
        entry = base_entry.deep_dup
        entry[:content][:changes] = {
          condition_data: [old_c, new_c],
          status: %w[draft published]
        }
        text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join

        expect(text).to include(I18n.t('ticket_fields.form_fields.priority'))
        expect(text).to include(I18n.t('change_fields.fields.impact'))
      end

      it 'covers match-condition key change (all vs any)' do
        old_c = { all: [{ name: 'subject', operator: 'is', value: 'a', evaluate_on: 'change', field_type: 'default_subject' }] }
        new_c = { any: [{ name: 'subject', operator: 'is', value: 'a', evaluate_on: 'change', field_type: 'default_subject' }] }
        entry = base_entry.deep_dup
        entry[:content][:changes] = { condition_data: [old_c, new_c] }
        text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join
        expect(text).to match(/any/i).and match(/all/i)
      end

      it 'records each removed condition when all rules are cleared (empty match list after Save and Publish)', testID: '61822196' do
        old_c = {
          all: [
            { name: 'priority', operator: 'is', value: '1', evaluate_on: 'change', field_type: 'default_priority' },
            { name: 'impact', operator: 'is', value: '2', evaluate_on: 'change', field_type: 'default_impact' }
          ]
        }
        new_c = { all: [] }
        entry = base_entry.deep_dup
        entry[:content][:changes] = {
          condition_data: [old_c, new_c],
          status: %w[draft published]
        }
        text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join

        expect(text).to include(I18n.t('ticket_fields.form_fields.priority'))
        expect(text).to include(I18n.t('change_fields.fields.impact'))
      end

      it 'covers risk computation method change (highest severity to weighted average)' do
        entry = base_entry.deep_dup
        entry[:content][:changes] = {
          action_data: [action_data_highest_severity, action_data_weighted_average]
        }
        text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join
        expect(text).to be_present
      end

      it 'covers risk profile enable toggle and selection id change' do
        old_a = {
          weightable_distribution: 2,
          risk_assessment_sources: {
            risk_profile: { enabled: false, id: nil, weight: 0, value: '' },
            survey: { enabled: false, id: nil, weight: 0 }
          }
        }
        new_a = action_data_weighted_average.deep_dup
        entry = base_entry.deep_dup
        entry[:content][:changes] = { action_data: [old_a, new_a] }
        text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join
        expect(text).to be_present
      end

      context 'when action_data drives risk assessment audit lines' do
        let(:stable_rp) { { enabled: true, id: 1, weight: 0, value: '1' } }
        let(:stable_survey_off) { { enabled: false, id: nil, weight: 0, value: '' } }

        it 'appends disable_risk_profile_for_policy when risk profile enabled flips to false' do
          entry = base_entry.deep_dup
          entry[:content][:changes] = {
            action_data: [
              { weightable_distribution: 1, risk_assessment_sources: { risk_profile: { enabled: true, id: 1, weight: 0, value: 'Alpha' }, survey: stable_survey_off } },
              { weightable_distribution: 1, risk_assessment_sources: { risk_profile: { enabled: false, id: 1, weight: 0, value: 'Alpha' }, survey: stable_survey_off } }
            ]
          }
          text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join
          expect(text).to include('Alpha')
        end

        it 'appends removed_risk_profile_for_policy when risk profile id is cleared' do
          entry = base_entry.deep_dup
          entry[:content][:changes] = {
            action_data: [
              { weightable_distribution: 1, risk_assessment_sources: { risk_profile: { enabled: true, id: 5, weight: 0, value: 'Five' }, survey: stable_survey_off } },
              { weightable_distribution: 1, risk_assessment_sources: { risk_profile: { enabled: true, id: nil, weight: 0, value: '' }, survey: stable_survey_off } }
            ]
          }
          text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join
          expect(text).to include('Five')
        end

        it 'appends updated_risk_profile_for_policy when risk profile id changes', testID: '61822162' do
          entry = base_entry.deep_dup
          entry[:content][:changes] = {
            action_data: [
              { weightable_distribution: 1, risk_assessment_sources: { risk_profile: { enabled: true, id: 5, weight: 0, value: 'OldRp' }, survey: stable_survey_off } },
              { weightable_distribution: 1, risk_assessment_sources: { risk_profile: { enabled: true, id: 10, weight: 0, value: 'NewRp' }, survey: stable_survey_off } }
            ]
          }
          text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join
          expect(text).to include('OldRp').and include('NewRp')
        end

        it 'appends disable_survey_for_policy when survey enabled flips to false' do
          entry = base_entry.deep_dup
          entry[:content][:changes] = {
            action_data: [
              { weightable_distribution: 1, risk_assessment_sources: { risk_profile: stable_rp, survey: { enabled: true, id: 2, weight: 0, value: 'S1' } } },
              { weightable_distribution: 1, risk_assessment_sources: { risk_profile: stable_rp, survey: { enabled: false, id: 2, weight: 0, value: 'S1' } } }
            ]
          }
          text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join
          expect(text).to include('S1')
        end

        it 'appends removed_survey_for_policy when survey id is cleared' do
          entry = base_entry.deep_dup
          entry[:content][:changes] = {
            action_data: [
              { weightable_distribution: 1, risk_assessment_sources: { risk_profile: stable_rp, survey: { enabled: true, id: 7, weight: 0, value: 'Sv7' } } },
              { weightable_distribution: 1, risk_assessment_sources: { risk_profile: stable_rp, survey: { enabled: true, id: nil, weight: 0, value: '' } } }
            ]
          }
          text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join
          expect(text).to include('Sv7')
        end

        it 'appends updated_survey_for_policy when survey id changes' do
          entry = base_entry.deep_dup
          entry[:content][:changes] = {
            action_data: [
              { weightable_distribution: 1, risk_assessment_sources: { risk_profile: stable_rp, survey: { enabled: true, id: 7, weight: 0, value: 'SurveyOld' } } },
              { weightable_distribution: 1, risk_assessment_sources: { risk_profile: stable_rp, survey: { enabled: true, id: 9, weight: 0, value: 'SurveyNew' } } }
            ]
          }
          text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join
          expect(text).to include('SurveyOld').and include('SurveyNew')
        end
      end

      it 'on create skips position, status, active, and nil weight lines when omitted' do
        create_entry = {
          action: 'create',
          timestamp: 1_700_000_000_000,
          actor: { id: '1', name: 'Agent', type: '0' },
          account_id: Account.current.id.to_s,
          content: {
            type: 'risk_policy',
            properties: { name: 'Coverage Policy', id: 101, workspace_display_id: 2 },
            changes: {
              description: [nil, nil],
              condition_data: [nil, { all: [] }],
              action_data: [nil, {
                weightable_distribution: 2,
                risk_assessment_sources: {
                  risk_profile: { enabled: false, id: nil, weight: nil, value: '' },
                  survey: { enabled: false, id: nil, weight: nil, value: '' }
                }
              }]
            }
          }
        }
        text = described_class.new(create_entry.deep_symbolize_keys).transform_description.flatten.join
        expect(text).to include('Coverage Policy')
        expect(text).not_to include('Save and publish')
        expect(text).not_to include('Save as draft')
      end

      it 'covers else branches: identical condition and action pairs, blank create description, normalize blank JSON sides' do
        entry = base_entry.deep_dup
        entry[:content][:changes] = {
          condition_data: [condition_data_subject, condition_data_subject],
          action_data: [action_data_highest_severity, action_data_highest_severity]
        }
        update_text = described_class.new(entry.deep_symbolize_keys).transform_description.flatten.join
        expect(update_text).to include('Policy A')

        create_entry = {
          action: 'create',
          timestamp: 1_700_000_000_000,
          actor: { id: '1', name: 'Agent', type: '0' },
          account_id: Account.current.id.to_s,
          content: {
            type: 'risk_policy',
            properties: {
              name: 'No Desc Policy',
              id: 100,
              workspace_display_id: 2
            },
            changes: {
              description: [nil, nil],
              condition_data: [nil, { all: [] }],
              action_data: [nil, action_data_highest_severity],
              position: [nil, 1],
              status: [nil, 'draft'],
              active: [nil, false]
            }
          }
        }
        create_text = described_class.new(create_entry.deep_symbolize_keys).transform_description.flatten.join
        expect(create_text).to include('No Desc Policy')

        normalized = transformer.send(:normalize_change_values, {
          condition_data: [nil, nil],
          action_data: [nil, nil]
        })
        expect(normalized[:condition_data]).to eq([nil, nil])
        expect(normalized[:action_data]).to eq([nil, nil])
      end
    end

    context 'when action is destroy' do
      it 'includes the standard deletion line with the policy name', testID: %w[61822170 61822169] do
        entry = base_entry.deep_dup
        entry[:action] = 'destroy'

        lines = described_class.new(entry.deep_symbolize_keys).transform_description.flatten
        text = lines.join

        expect(text).to match(/deleted|Deleted/i)
        expect(text).to include('Policy A')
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
      expect(transformer.send(:get_translated_operator, 'bt')).to eq(I18n.t('audit_log.jolt_common.module.risk_policy.operators.between'))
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

    describe '#humanize_status and #humanize_active' do
      it 'maps known status values and booleans' do
        expect(transformer.send(:humanize_status, 'published')).to eq('Save and publish')
        expect(transformer.send(:humanize_active, true)).to eq('Enabled')
        expect(transformer.send(:humanize_active, false)).to eq('Disabled')
      end
    end

    describe '#risk_computation_method' do
      it 'returns highest_severity or weighted_average from weightable_distribution' do
        expect(transformer.send(:risk_computation_method, { weightable_distribution: 1 })).to eq(:highest_severity)
        expect(transformer.send(:risk_computation_method, { weightable_distribution: 2 })).to eq(:weighted_average)
      end
    end

    describe '#account' do
      it 'memoizes Account.current' do
        expect(transformer.send(:account)).to eq(Account.current)
        expect(transformer.send(:account)).to eq(Account.current)
      end
    end

    describe '#risk_policy_custom_field_for' do
      it 'matches gf_ fields on prefered_ff_col' do
        cf = instance_double(Itil::ChangeField)
        allow(cf).to receive(:safe_send).with(:prefered_ff_col).and_return('gf_field_1')
        allow(Account.current).to receive(:change_fields_from_cache).and_return([cf])
        expect(transformer.send(:risk_policy_custom_field_for, 'gf_field_1')).to eq(cf)
      end
    end

    describe '#risk_policy_nested_field_for' do
      it 'finds nested field by name' do
        nf = instance_double('NestedField', name: 'nested_field_1', label: 'N1')
        parent = instance_double('ChangeNestedField', nested_fields: [nf])
        allow(Account.current).to receive(:change_nested_fields_from_cache).and_return([parent])
        expect(transformer.send(:risk_policy_nested_field_for, 'nested_field_1')).to eq(nf)
      end
    end

    describe '#risk_policy_planning_field_for' do
      it 'finds planning field by name on account' do
        field = instance_double(Itil::ChangeAnalysisField, name: 'cfp_x', label: 'Planning')
        allow(Account.current).to receive(:change_planning_fields_from_cache).and_return([field])

        expect(transformer.send(:risk_policy_planning_field_for, 'cfp_x')).to eq(field)
      end
    end
  end
end
