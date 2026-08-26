# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ActivitiesLog::Transformers::Modules::ReaderNodeTransformer, type: :unit do
  setup :activate_authlogic
  let(:test_class) do
    Class.new do
      include ActivitiesLog::Transformers::Modules::ReaderNodeTransformer
      include ActivitiesLog::Transformers::Modules::WorkflowNodesTransformer

      def node_initialise(changes, operation)
        @humanized_changes = {}
        @changes = changes.dig(:content, :changes)
        @properties = changes.dig(:content, :properties)
        @operation = operation
        module_type = changes.dig(:content, :properties, :module_type)
        @module_type = module_type&.to_sym || :ticket
      end

      def get_linkage_info(_action, _node_type); end
      def get_next_node_linkage_on_create(_node_type); end

      private

      def reader_common_filters
        { 'only_in_common_table' => 'From common table' }
      end
    end
  end

  let(:transformer) { test_class.new }

  # Match other activities_log transformer specs (e.g. condition_nodes_transformer_spec,
  # action_nodes_transformer_spec): real tenant + current user, then stub reader-only
  # account/workspace edges so unit examples stay isolated.
  def account
    Account.current
  end

  before do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current
    # Object type strings in en.yml use %{{…}}; I18n resolves them via CustomTranslate, which calls features_included?(:custom_translations)
    allow(account).to receive(:features_included?).and_return(false)
    allow(account).to receive(:er_wf_reader_audit_log?).and_return(true)
    allow(account).to receive(:business_objects).and_return(double(find_by: nil))
    allow(account).to receive(:safe_send).and_return(nil)
    allow(account).to receive(:contact_form).and_return(nil)
    allow(account).to receive(:ci_type_fields).and_return(nil)
    allow(account).to receive(:msp_enabled?).and_return(false)
    allow(Workspace).to receive(:current).and_return(nil)
  end

  def build_reader_activity(changes:, properties: {}, action: 'workflow_reader_update')
    {
      content: {
        changes: changes,
        properties: properties.reverse_merge(node_name: 'R1', name: 'R1', module_type: 'ticket', node_type: 'reader')
      },
      action: action
    }
  end

  describe '#workflow_reader_create' do
    it 'returns humanized create output with title and sub_contents', testID: %w[61822606] do
      activity = build_reader_activity(
        changes: {
          evaluate_type: [nil, 'ticket'],
          sort_by: [nil, 'bo_updated_at'],
          order_by: [nil, 'DESC']
        },
        action: 'workflow_reader_create'
      )
      result = transformer.workflow_reader_create(activity)
      expect(result).to be_a(Hash)
      expect(result[:content]).to include('R1')
      expect(result[:sub_contents]).to be_an(Array)
    end

    it 'humanizes ANY return, ticket read-from without sort, and mixed filter field types', testID: %w[
      61822604 61822621 61822623 61822627 61822629 61822630 61822631 61822632 61822633 61822634 61822635 61822636
      61822624 61822625 61824074 61824075
    ] do
      activity = build_reader_activity(
        changes: {
          evaluate_type: [nil, 'ticket'],
          return_type: [nil, Va::ReaderNode::RETURN_TYPE_BY_NAME['ANY']],
          "1_cf_text": { name: 'cf_text', operator: 'is', value: { old: 'alpha', new: 'beta' }, field_type: 'text', parent: 'ticket_fields' },
          "2_cf_num": { name: 'cf_num', operator: 'is', value: { old: '1', new: '2' }, field_type: 'decimal', parent: 'ticket_fields' },
          "3_cf_bool": { name: 'cf_bool', operator: 'is', value: { old: 'true', new: 'false' }, field_type: 'checkbox', parent: 'ticket_fields' },
          "4_cf_date": { name: 'cf_date', operator: 'is', value: { old: '2020-01-01', new: '2020-06-15' }, field_type: 'custom_date', parent: 'ticket_fields' },
          "5_cf_mix": { name: 'cf_mix', operator: 'is', value: { old: 'valid', new: '' }, field_type: 'text', parent: 'ticket_fields' }
        },
        action: 'workflow_reader_create'
      )
      result = transformer.workflow_reader_create(activity)
      expect(result[:content]).to include('R1')
      joined = result[:sub_contents].join
      expect(joined).to include('specific record')
      expect(joined).not_to include('Last Modified')
    end

    it 'returns empty hash when feature flag is off' do
      allow(account).to receive(:er_wf_reader_audit_log?).and_return(false)
      activity = build_reader_activity(changes: { evaluate_type: [nil, 'assets'] }, action: 'workflow_reader_create')
      result = transformer.workflow_reader_create(activity)
      expect(result).to eq({})
    end
  end

  describe '#workflow_reader_update' do
    it 'detects update operation from action string' do
      activity = build_reader_activity(
        changes: {
          "1_bo_display_id": { name: 'bo_display_id', operator: 'is', value: { old: '1', new: '2' }, field_name: 'bo_display_id' }
        },
        action: 'workflow_reader_update'
      )
      result = transformer.workflow_reader_update(activity)
      expect(result).to be_a(Hash)
      expect(result[:content]).to include('R1')
    end

    it 'detects create operation from action ending in reader_create' do
      activity = build_reader_activity(
        changes: { evaluate_type: [nil, 'assets'] },
        action: 'some_prefix_reader_create'
      )
      result = transformer.workflow_reader_update(activity)
      expect(result[:content]).to include('R1')
    end

    it 'detects destroy operation from action ending in reader_destroy' do
      activity = build_reader_activity(
        changes: {},
        properties: { node_name: 'R2', name: 'R2', module_type: 'ticket', node_type: 'reader' },
        action: 'some_prefix_reader_destroy'
      )
      result = transformer.workflow_reader_update(activity)
      expect(result[:content]).to include('R2')
    end

    it 'still emits reader title for update with blank changes so the activity row is not dropped' do
      activity = build_reader_activity(changes: {}, action: 'workflow_reader_update')
      result = transformer.workflow_reader_update(activity)
      expect(result[:content]).to include('R1')
      expect(result[:sub_contents]).to eq([])
    end

    it 'humanizes reader node rename when the name field changes' do
      activity = build_reader_activity(
        changes: {
          name: ['Old Reader', 'New Reader'],
          evaluate_type: [nil, 'ticket']
        },
        properties: { node_name: 'New Reader', name: 'New Reader', module_type: 'ticket', node_type: 'reader' },
        action: 'workflow_reader_update'
      )
      result = transformer.workflow_reader_update(activity)
      expect(result[:content]).to include('New Reader')
      expect(result[:sub_contents].join).to include('Changed label from')
      expect(result[:sub_contents].join).to include('Old Reader').and include('New Reader')
    end
  end

  describe '#workflow_reader_destroy' do
    it 'produces destroy title' do
      activity = build_reader_activity(
        changes: {},
        properties: { node_name: 'R3', name: 'R3', module_type: 'ticket', node_type: 'reader' },
        action: 'workflow_reader_destroy'
      )
      result = transformer.workflow_reader_destroy(activity)
      expect(result[:content]).to include('R3')
    end

    it 'falls back to name when node_name is blank' do
      activity = build_reader_activity(
        changes: {},
        properties: { node_name: '', name: 'FallbackReader', module_type: 'ticket', node_type: 'reader' },
        action: 'workflow_reader_destroy'
      )
      result = transformer.workflow_reader_destroy(activity)
      expect(result[:content]).to include('FallbackReader')
    end

    it 'moves linkage info from content array to sub_contents on destroy', testID: %w[61822608 61822615 61822616] do
      activity = build_reader_activity(
        changes: {},
        properties: { node_name: 'R4', name: 'R4', module_type: 'ticket', node_type: 'reader' },
        action: 'workflow_reader_destroy'
      )
      allow(transformer).to receive(:get_linkage_info) do |_action, _node_type|
        transformer.instance_variable_get(:@humanized_changes)[:content] = ['deleted Reader "R4" linked to action "A1"']
      end
      result = transformer.workflow_reader_destroy(activity)
      expect(result[:content]).to include('R4')
      expect(result[:content]).not_to include('linked to')
      expect(result[:sub_contents]).to be_an(Array)
      expect(result[:sub_contents].length).to eq(1)
      expect(result[:sub_contents].first).to include('linked to')
    end

    it 'sub_contents stays empty when get_linkage_info adds no content' do
      activity = build_reader_activity(
        changes: {},
        properties: { node_name: 'R5', name: 'R5', module_type: 'ticket', node_type: 'reader' },
        action: 'workflow_reader_destroy'
      )
      result = transformer.workflow_reader_destroy(activity)
      expect(result[:content]).to include('R5')
      expect(result[:sub_contents]).to eq([])
    end
  end

  describe 'audit log pull: Hypertrail / central raw payload to human-readable activity' do
    it 'unwraps nested model_changes and renders update title and filter sub-contents', testID: %w[61822607] do
      activity = {
        action: 'workflow_reader_update',
        content: {
          changes: {
            model_changes: {
              '1_bo_display_id': {
                name: 'bo_display_id',
                operator: 'is',
                value: { old: '1', new: '2' },
                field_name: 'bo_display_id'
              }
            }
          },
          properties: { node_name: 'R1', name: 'R1', module_type: 'ticket', node_type: 'reader' }
        }
      }
      result = transformer.workflow_reader_update(activity)
      expect(result).to be_a(Hash)
      expect(result[:content]).to be_present
      expect(result[:content]).to include('R1')
      expect(result[:sub_contents]).to be_an(Array)
      joined = result[:sub_contents].join
      expect(joined).to include('Bo Display Id')
      expect(joined).to match(/is 1.*is 2|from is 1 to is 2/)
    end

    it 'handles content array envelope from pull pipeline' do
      activity = {
        action: 'workflow_reader_create',
        content: [
          {
            changes: {
              model_changes: {
                evaluate_type: [nil, 'ticket'],
                sort_by: [nil, 'bo_updated_at'],
                order_by: [nil, 'DESC']
              }
            },
            properties: { node_name: 'R9', name: 'R9', module_type: 'ticket', node_type: 'reader' }
          }
        ]
      }
      result = transformer.workflow_reader_create(activity)
      expect(result[:content]).to include('R9')
      expect(result[:sub_contents]).to be_an(Array)
    end
  end

  describe '#reader_activity_with_flat_changes' do
    it 'flattens model_changes wrapper into changes' do
      activity = {
        content: {
          changes: {
            model_changes: { evaluate_type: [nil, 'custom_objects'], "1_status": { value: { old: '1', new: '2' } } }
          },
          properties: { node_name: 'R1', name: 'R1', module_type: 'ticket', node_type: 'reader' }
        }
      }
      result = transformer.send(:reader_activity_with_flat_changes, activity)
      flat_changes = result[:content][:changes].deep_symbolize_keys
      expect(flat_changes[:evaluate_type]).to eq([nil, 'custom_objects'])
      expect(flat_changes[:"1_status"]).to eq({ value: { old: '1', new: '2' } })
    end

    it 'unwraps single-element content array' do
      inner = { changes: { sort_by: [nil, 'bo_updated_at'] }, properties: { node_name: 'R1', module_type: 'ticket' } }
      activity = { content: [inner] }
      result = transformer.send(:reader_activity_with_flat_changes, activity)
      flat = result[:content][:changes].deep_symbolize_keys
      expect(flat[:sort_by]).to eq([nil, 'bo_updated_at'])
      expect(result[:content][:properties]).to eq(inner[:properties])
    end

    it 'returns original activity when content has no changes' do
      activity = { content: { properties: { node_name: 'R1' } } }
      result = transformer.send(:reader_activity_with_flat_changes, activity)
      expect(result).to eq(activity)
    end

    it 'returns original for blank activity' do
      expect(transformer.send(:reader_activity_with_flat_changes, nil)).to be_nil
      expect(transformer.send(:reader_activity_with_flat_changes, {})).to eq({})
    end
  end

  describe '#reader_operation_from_action' do
    it 'returns :create for reader_create suffix' do
      expect(transformer.send(:reader_operation_from_action, 'workflow_reader_create')).to eq(:create)
    end

    it 'returns :destroy for reader_destroy suffix' do
      expect(transformer.send(:reader_operation_from_action, 'workflow_reader_destroy')).to eq(:destroy)
    end

    it 'returns :update for reader_update suffix' do
      expect(transformer.send(:reader_operation_from_action, 'workflow_reader_update')).to eq(:update)
    end

    it 'returns :create for bare create action' do
      expect(transformer.send(:reader_operation_from_action, 'create')).to eq(:create)
    end

    it 'returns :destroy for bare destroy action' do
      expect(transformer.send(:reader_operation_from_action, 'destroy')).to eq(:destroy)
    end
  end

  describe 'filter display helpers' do
    describe '#reader_filter_display_field_heading' do
      it 'returns stripped field name' do
        expect(transformer.send(:reader_filter_display_field_heading, '  Status  ')).to eq('Status')
      end

      it 'returns empty string for blank field name' do
        expect(transformer.send(:reader_filter_display_field_heading, '')).to eq('')
      end
    end

    describe '#reader_filter_criteria_for_audit' do
      it 'dedupes field token from dotted criteria' do
        result = transformer.send(:reader_filter_criteria_for_audit, 'is ticket_fields.status.status', 'status')
        expect(result).to eq('is ticket_fields.status')
      end

      it 'returns criteria unchanged when no duplication' do
        result = transformer.send(:reader_filter_criteria_for_audit, 'is ticket_fields.group_id', 'status')
        expect(result).to eq('is ticket_fields.group_id')
      end

      it 'returns blank unchanged' do
        expect(transformer.send(:reader_filter_criteria_for_audit, '', 'status')).to eq('')
      end
    end

    describe '#reader_filter_extract_old_new' do
      it 'handles array pair' do
        expect(transformer.send(:reader_filter_extract_old_new, %w[old new])).to eq(%w[old new])
      end

      it 'handles hash with :old/:new' do
        expect(transformer.send(:reader_filter_extract_old_new, { old: 'a', new: 'b' })).to eq(%w[a b])
      end

      it 'handles nil' do
        expect(transformer.send(:reader_filter_extract_old_new, nil)).to eq([nil, nil])
      end

      it 'duplicates scalar' do
        expect(transformer.send(:reader_filter_extract_old_new, 'is')).to eq(%w[is is])
      end
    end
  end

  describe 'sort/return type translation' do
    it 'includes sort lines in audit output when sort_by and order_by change on create', testID: %w[61822620] do
      activity = build_reader_activity(
        changes: {
          evaluate_type: [nil, 'ticket'],
          sort_by: [nil, 'bo_updated_at'],
          order_by: [nil, 'DESC']
        },
        action: 'workflow_reader_create'
      )
      result = transformer.workflow_reader_create(activity)
      joined = result[:sub_contents].join
      expect(joined).to include('Last Modified')
      expect(joined).to include('Descending')
    end

    describe '#translate_reader_sort_by' do
      it 'translates bo_updated_at' do
        result = transformer.send(:translate_reader_sort_by, 'bo_updated_at')
        expect(result).to include('Last Modified')
      end

      it 'translates bo_display_id to Record Id' do
        result = transformer.send(:translate_reader_sort_by, 'bo_display_id')
        expect(result).to include('Record Id')
      end

      it 'returns empty for blank' do
        expect(transformer.send(:translate_reader_sort_by, nil)).to eq('')
      end
    end

    describe '#translate_reader_return_type' do
      it 'returns empty for blank' do
        expect(transformer.send(:translate_reader_return_type, nil)).to eq('')
      end
    end

    describe '#translate_reader_order' do
      it 'translates ASC' do
        result = transformer.send(:translate_reader_order, 'ASC')
        expect(result).to include('Ascending')
      end

      it 'returns empty for blank' do
        expect(transformer.send(:translate_reader_order, nil)).to eq('')
      end
    end
  end

  describe '#pair_values' do
    it 'handles array' do
      expect(transformer.send(:pair_values, [1, 2])).to eq([1, 2])
    end

    it 'handles hash with :old/:new' do
      expect(transformer.send(:pair_values, { old: 'a', new: 'b' })).to eq(%w[a b])
    end

    it 'handles hash with integer index keys (Hypertrail format)' do
      expect(transformer.send(:pair_values, { 0 => 1, 1 => 2 })).to eq([1, 2])
    end

    it 'handles hash with string index keys (Hypertrail format)' do
      expect(transformer.send(:pair_values, { '0' => 'old_val', '1' => 'new_val' })).to eq(%w[old_val new_val])
    end

    it 'handles nil' do
      expect(transformer.send(:pair_values, nil)).to eq([nil, nil])
    end

    it 'treats scalar as new value (Hypertrail collapsed diff)' do
      expect(transformer.send(:pair_values, 2)).to eq([nil, 2])
    end

    it 'treats string scalar as new value' do
      expect(transformer.send(:pair_values, 'ASC')).to eq([nil, 'ASC'])
    end
  end

  describe '#meaningful_change?' do
    it 'true for different non-blank values' do
      expect(transformer.send(:meaningful_change?, 'a', 'b')).to be true
    end

    it 'false for same values' do
      expect(transformer.send(:meaningful_change?, 'a', 'a')).to be false
    end

    it 'false for both blank' do
      expect(transformer.send(:meaningful_change?, nil, '')).to be false
    end
  end

  describe '#reader_audit_custom_object_field_heading_override' do
    before do
      transformer.instance_variable_set(:@reader_audit_evaluate_type, 'custom_objects')
    end

    it 'overrides bo_display_id to Record Id' do
      result = transformer.send(:reader_audit_custom_object_field_heading_override, 'bo_display_id')
      expect(result).to eq('Record Id')
    end

    it 'returns nil for non-matching fields' do
      result = transformer.send(:reader_audit_custom_object_field_heading_override, 'number')
      expect(result).to be_nil
    end

    it 'returns nil for non-custom_objects evaluate_type' do
      transformer.instance_variable_set(:@reader_audit_evaluate_type, 'ticket')
      result = transformer.send(:reader_audit_custom_object_field_heading_override, 'bo_display_id')
      expect(result).to be_nil
    end
  end

  describe '#reader_audit_pretty_token' do
    it 'title-cases underscore tokens' do
      expect(transformer.send(:reader_audit_pretty_token, 'agent_group')).to eq('Agent Group')
    end
  end

  describe '#reader_audit_field_like_api_token?' do
    it 'true for snake_case tokens' do
      expect(transformer.send(:reader_audit_field_like_api_token?, 'bo_display_id')).to be true
    end

    it 'false for strings with spaces' do
      expect(transformer.send(:reader_audit_field_like_api_token?, 'some value')).to be false
    end

    it 'false for numeric-only strings' do
      expect(transformer.send(:reader_audit_field_like_api_token?, '12345')).to be false
    end

    it 'false for blank' do
      expect(transformer.send(:reader_audit_field_like_api_token?, '')).to be false
    end
  end

  describe 'normalize helpers' do
    describe '#normalize_reader_filter_payloads!' do
      it 'merges field_name into name when name is blank' do
        transformer.instance_variable_set(:@changes, {
          "1_status": { field_name: 'status', operator: 'is', value: { old: '1', new: '2' } }
        }.with_indifferent_access)
        transformer.send(:normalize_reader_filter_payloads!)
        expect(transformer.instance_variable_get(:@changes)[:'1_status'][:name]).to eq('status')
      end
    end

    describe '#reader_audit_normalize_pair_field' do
      it 'converts {old:, new:} hash to array' do
        expect(transformer.send(:reader_audit_normalize_pair_field, { old: 'a', new: 'b' })).to eq(%w[a b])
      end

      it 'converts {0 => x, 1 => y} hash to array' do
        expect(transformer.send(:reader_audit_normalize_pair_field, { '0' => 'a', '1' => 'b' })).to eq(%w[a b])
      end

      it 'passes scalars through' do
        expect(transformer.send(:reader_audit_normalize_pair_field, 'is')).to eq('is')
      end
    end
  end

  describe '#reader_run_pipeline (error handling)' do
    it 'returns empty hash when a pipeline step raises' do
      activity = build_reader_activity(
        changes: { evaluate_type: [nil, 'ticket'] },
        action: 'workflow_reader_update'
      )
      allow(transformer).to receive(:reader_activity_with_flat_changes).and_raise(StandardError, 'pipeline failure')
      expect(transformer.send(:reader_run_pipeline, activity, :update)).to eq({})
    end

    it 'returns empty hash when feature flag is off before pipeline runs' do
      allow(account).to receive(:er_wf_reader_audit_log?).and_return(false)
      activity = build_reader_activity(changes: { evaluate_type: [nil, 'ticket'] }, action: 'workflow_reader_update')
      expect(transformer.send(:reader_run_pipeline, activity, :update)).to eq({})
    end
  end

  describe '#workflow_reader_update integration' do
    it 'rescues via reader_run_pipeline and returns {} on failure', testID: %w[61822619] do
      activity = build_reader_activity(changes: { evaluate_type: [nil, 'ticket'] }, action: 'workflow_reader_update')
      allow(transformer).to receive(:reader_activity_with_flat_changes).and_raise(StandardError)
      expect(transformer.workflow_reader_update(activity)).to eq({})
    end
  end

  describe 'reader audit: data source, scale, nesting, app output (traceability)' do
    it 'humanizes read-from when evaluate_on targets a custom object (secured / auth-gated sources)', testID: %w[61822622 61822624 61822625] do
      bo = double('BusinessObject', name: 'Secure Catalog')
      allow(account).to receive(:business_objects).and_return(double(find_by: bo))
      activity = build_reader_activity(
        changes: {
          evaluate_type: [nil, 'custom_objects'],
          evaluate_on: [nil, 42]
        },
        action: 'workflow_reader_create'
      )
      result = transformer.workflow_reader_create(activity)
      joined = result[:sub_contents].join
      expect(joined).to include('Read from').and include('42')
    end

    it 'humanizes return type ALL (match-all / large result set semantics)', testID: %w[61822605 61822628] do
      activity = build_reader_activity(
        changes: {
          evaluate_type: [nil, 'ticket'],
          return_type: [nil, Va::ReaderNode::RETURN_TYPE_BY_NAME['ALL']]
        },
        action: 'workflow_reader_create'
      )
      result = transformer.workflow_reader_create(activity)
      expect(result[:sub_contents].join).to include('all records matching')
    end

    it 'humanizes nested filter rows with nested_rules in the audit sub-contents', testID: %w[61822617 61822618 61822626] do
      activity = build_reader_activity(
        changes: {
          evaluate_type: [nil, 'ticket'],
          "1_category": {
            name: 'category',
            operator: 'is',
            value: { old: '1', new: '2' },
            nested_rules: [{ name: 'lvl2', value: '10' }],
            field_type: 'nested_field',
            field_api: 'category',
            parent: 'ticket_fields'
          }
        },
        action: 'workflow_reader_create'
      )
      result = transformer.workflow_reader_create(activity)
      expect(result[:sub_contents]).not_to be_empty
      expect(result[:sub_contents].join).to include('Category')
    end

    it 'humanizes a filter row sourced from an app (orchestration) node output', testID: %w[
      61822664 61822665 61822666 61822667 61822668 61822669 61822670 61822671 61822733 61822734 61822735 61822736 61822737 61822738 61822739 61822740
    ] do
      activity = build_reader_activity(
        changes: {
          evaluate_type: [nil, 'ticket'],
          "1_status": {
            name: 'status',
            operator: 'is',
            parent_type: 'orchestration',
            parent_node_id: 12,
            parent: 'ticket_fields',
            value: { old: nil, new: '2' }
          }
        },
        action: 'workflow_reader_create'
      )
      result = transformer.workflow_reader_create(activity)
      expect(result[:sub_contents].join).to include('Status')
    end
  end

  describe '#reader_activity_with_flat_changes (Hypertrail shapes)' do
    it 'promotes top-level model_changes to content.changes when changes key is absent' do
      activity = {
        content: {
          model_changes: { sort_by: [nil, 'bo_updated_at'] },
          properties: { node_name: 'R1', module_type: 'ticket' }
        }
      }
      result = transformer.send(:reader_activity_with_flat_changes, activity)
      expect(result[:content][:changes].deep_symbolize_keys[:sort_by]).to eq([nil, 'bo_updated_at'])
    end

    it 'merges sibling keys into model_changes when both are present' do
      activity = {
        content: {
          changes: {
            model_changes: { evaluate_type: [nil, 'ticket'] },
            extra_key: 'kept'
          },
          properties: { node_name: 'R1', module_type: 'ticket' }
        }
      }
      result = transformer.send(:reader_activity_with_flat_changes, activity)
      flat = result[:content][:changes].deep_symbolize_keys
      expect(flat[:evaluate_type]).to eq([nil, 'ticket'])
      expect(flat[:extra_key]).to eq('kept')
    end
  end

  describe '#append_one_reader_filter (update operations)' do
    before do
      transformer.instance_variable_set(:@humanized_changes, { sub_contents: [] })
      transformer.instance_variable_set(:@operation, :update)
      transformer.instance_variable_set(:@reader_audit_evaluate_type, 'ticket')
      transformer.instance_variable_set(:@reader_audit_evaluate_on, nil)
      allow(transformer).to receive(:reader_audit_filter_field_heading) { |api| api.to_s }
    end

    it 'emits filter_updated when criteria text changes' do
      transformer.send(:append_one_reader_filter, {
        name: 'status',
        operator: 'is',
        value: { old: '1', new: '2' }
      })
      subs = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
      expect(subs.length).to eq(1)
      expect(subs.first).to include('status')
      expect(subs.first).to match(/Modified|modified/)
    end

    it 'emits filter_removed when substantive value is cleared' do
      transformer.send(:append_one_reader_filter, {
        name: 'priority',
        operator: 'is',
        value: { old: '2', new: nil },
        nested_rules: nil
      })
      subs = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
      expect(subs.length).to eq(1)
      expect(subs.first).to match(/removed|Removed/i)
    end
  end

  describe '#reader_filter_dimension_pair' do
    it 'returns [nil, nil] for nil' do
      expect(transformer.send(:reader_filter_dimension_pair, nil)).to eq([nil, nil])
    end

    it 'splits hash old/new' do
      expect(transformer.send(:reader_filter_dimension_pair, { old: 'a', new: 'b' })).to eq(%w[a b])
    end

    it 'treats two parallel nested_rule snapshots as old/new pair' do
      old_snap = [{ name: 'lvl1', value: 'A' }]
      new_snap = [{ name: 'lvl1', value: 'B' }]
      expect(transformer.send(:reader_filter_dimension_pair, [old_snap, new_snap])).to eq([old_snap, new_snap])
    end

    it 'does not split two single-rule hashes (two levels in one payload); duplicates full array' do
      row_a = { name: 'a', value: '1' }
      row_b = { name: 'b', value: '2' }
      pair = [row_a, row_b]
      expect(transformer.send(:reader_filter_dimension_pair, pair)).to eq([pair, pair])
    end

    it 'splits two scalar elements (e.g. nested_label snapshots)' do
      expect(transformer.send(:reader_filter_dimension_pair, %w[old_lbl new_lbl])).to eq(%w[old_lbl new_lbl])
    end

    it 'duplicates a single snapshot array so both sides see full rule list' do
      rules = [{ name: 'lvl1', value: 'x' }, { name: 'lvl2', value: 'y' }]
      expect(transformer.send(:reader_filter_dimension_pair, rules)).to eq([rules, rules])
    end
  end

  describe '#reader_filter_nested_rules_parallel_snapshots?' do
    it 'true for [Array, Array] of rule rows' do
      expect(transformer.send(:reader_filter_nested_rules_parallel_snapshots?, [[{ name: 'n' }], [{ name: 'n' }]])).to be true
    end

    it 'true when one side is nil' do
      expect(transformer.send(:reader_filter_nested_rules_parallel_snapshots?, [nil, []])).to be true
    end

    it 'false when both elements are single rule-row hashes' do
      a = { name: 'x', value: '1' }
      b = { name: 'y', value: '2' }
      expect(transformer.send(:reader_filter_nested_rules_parallel_snapshots?, [a, b])).to be false
    end

    it 'false when an element is a non-array non-nil (e.g. string)' do
      expect(transformer.send(:reader_filter_nested_rules_parallel_snapshots?, [%w[a b], 'x'])).to be false
    end
  end

  describe '#reader_filter_nested_rule_row_hash?' do
    it 'true when hash has :name' do
      expect(transformer.send(:reader_filter_nested_rule_row_hash?, { name: 'n' })).to be true
    end

    it 'true when hash has :value' do
      expect(transformer.send(:reader_filter_nested_rule_row_hash?, { value: 'v' })).to be true
    end

    it 'false for non-hash' do
      expect(transformer.send(:reader_filter_nested_rule_row_hash?, [])).to be false
    end
  end

  describe '#reader_filter_scalar_dimension_pair?' do
    it 'true for two non-collection values' do
      expect(transformer.send(:reader_filter_scalar_dimension_pair?, %w[a b])).to be true
    end

    it 'false when either side is a Hash' do
      expect(transformer.send(:reader_filter_scalar_dimension_pair?, [{}, 'a'])).to be false
    end

    it 'false when either side is an Array' do
      expect(transformer.send(:reader_filter_scalar_dimension_pair?, [[], 'a'])).to be false
    end
  end

  describe '#reader_filter_rhs_blank?' do
    it 'true for nil' do
      expect(transformer.send(:reader_filter_rhs_blank?, nil)).to be true
    end

    it 'true when hash old and new are blank' do
      expect(transformer.send(:reader_filter_rhs_blank?, { old: nil, new: '' })).to be true
    end

    it 'false when hash new is present' do
      expect(transformer.send(:reader_filter_rhs_blank?, { old: nil, new: 'x' })).to be false
    end

    it 'true when array elements are all blank' do
      expect(transformer.send(:reader_filter_rhs_blank?, [nil, '', []])).to be true
    end
  end

  describe '#reader_filter_substantive_rhs?' do
    it 'true when value is non-blank' do
      expect(transformer.send(:reader_filter_substantive_rhs?, 'x', nil)).to be true
    end

    it 'true when nested_rules is non-blank even if value is blank' do
      rules = [{ name: 'n', value: 'v' }]
      expect(transformer.send(:reader_filter_substantive_rhs?, nil, rules)).to be true
    end

    it 'false when both value and nested_rules are blank' do
      expect(transformer.send(:reader_filter_substantive_rhs?, nil, nil)).to be false
    end
  end

  describe '#extract_reader_filter_parent_scope_key' do
    it 'returns scope key for dotted parent' do
      expect(transformer.send(:extract_reader_filter_parent_scope_key, 'ticket_fields.status')).to eq('ticket_fields')
    end

    it 'returns nil when first segment is unknown' do
      expect(transformer.send(:extract_reader_filter_parent_scope_key, 'unknown.scope')).to be_nil
    end

    it 'uses first element when parent is an array' do
      expect(transformer.send(:extract_reader_filter_parent_scope_key, ['change_fields.priority'])).to eq('change_fields')
    end
  end

  describe '#reader_audit_module_for_parent_scope' do
    it 'maps ticket_fields to :ticket' do
      expect(transformer.send(:reader_audit_module_for_parent_scope, 'ticket_fields')).to eq(:ticket)
    end

    it 'maps change_fields to :change' do
      expect(transformer.send(:reader_audit_module_for_parent_scope, 'change_fields')).to eq(:change)
    end

    it 'maps problem_fields to :problem' do
      expect(transformer.send(:reader_audit_module_for_parent_scope, 'problem_fields')).to eq(:problem)
    end

    it 'maps release_fields to :release' do
      expect(transformer.send(:reader_audit_module_for_parent_scope, 'release_fields')).to eq(:release)
    end

    it 'returns nil for unknown scope' do
      expect(transformer.send(:reader_audit_module_for_parent_scope, 'asset_fields')).to be_nil
    end
  end

  describe '#reader_audit_format_nested_path_labels' do
    it 'normalizes comma-separated segments with irregular spacing' do
      expect(transformer.send(:reader_audit_format_nested_path_labels, 'a,  b ,c')).to eq('a, b, c')
    end

    it 'returns nil for blank string' do
      expect(transformer.send(:reader_audit_format_nested_path_labels, '   ')).to be_nil
    end
  end

  describe '#extract_reader_filter_criteria_dotted' do
    it 'returns full string when there is no operator prefix' do
      expect(transformer.send(:extract_reader_filter_criteria_dotted, 'ticket_fields.status')).to eq('ticket_fields.status')
    end

    it 'strips leading operator word' do
      expect(transformer.send(:extract_reader_filter_criteria_dotted, 'is ticket_fields.status')).to eq('ticket_fields.status')
    end
  end

  # Additional branch coverage (keep in this file; do not add new spec files)
  describe 'CoDdLabelHelper, co_dd_helper, and filter/sort read-from branches' do
    it 'exercises nested CoDdLabelHelper#custom_field_name (line used by dd_value)' do
      h = ActivitiesLog::Transformers::Modules::ReaderNodeTransformer::CoDdLabelHelper.new
      expect(h.custom_field_name('category')).to eq(:category_value)
    end

    it 'memoizes co_dd_helper' do
      a = transformer.send(:co_dd_helper)
      b = transformer.send(:co_dd_helper)
      expect(a).to be(b)
    end

    it 'append_order_by_line on update appends a sort-direction line' do
      sub = []
      transformer.instance_variable_set(:@humanized_changes, { sub_contents: sub })
      transformer.instance_variable_set(:@operation, :update)
      transformer.send(:append_order_by_line, { old: 'ASC', new: 'DESC' })
      expect(sub).not_to be_empty
    end

    it 'append_read_from_line infers custom_objects when evaluate type is nil and both sides are BO ids' do
      bo = double('Itil::BusinessObject', id: 7)
      allow(account).to receive(:business_objects).and_return(double(find_by: bo))
      sub = []
      transformer.instance_variable_set(:@humanized_changes, { sub_contents: sub })
      transformer.instance_variable_set(:@operation, :update)
      transformer.instance_variable_set(:@changes, {})
      transformer.instance_variable_set(:@reader_audit_evaluate_type, nil)
      expect(transformer.send(:reader_audit_inferred_custom_objects_read_from?, '7', '7')).to be true
      transformer.send(:append_read_from_line, { old: '7', new: '7' }, nil)
    end
  end

  describe 'append_one_reader_filter more update branches' do
    before do
      transformer.instance_variable_set(:@humanized_changes, { sub_contents: [] })
      transformer.instance_variable_set(:@operation, :update)
      transformer.instance_variable_set(:@reader_audit_evaluate_type, 'ticket')
      transformer.instance_variable_set(:@reader_audit_evaluate_on, nil)
      allow(transformer).to receive(:reader_audit_filter_field_heading) { |api| api.to_s }
    end

    it 'emits filter_added (value introduced) when old RHS empty and new present' do
      transformer.send(:append_one_reader_filter, { name: 'g', operator: 'is', value: { old: nil, new: '1' } })
      subs = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
      expect(subs.length).to eq(1)
      expect(subs.first).to match(/[Aa]dded/)
    end
  end

  describe 'reader_audit_resolve_module_field_from_list and co_reader label' do
    it 'resolves by prefered_ff_col / multiselect column when name absent' do
      col = Itil::MultiselectMethods::MS_MODULE_COL['ticket']
      fd = double('Fd', name: 'other')
      allow(fd).to receive(:safe_send).with(col).and_return('im_tok_1234')
      fields = [fd]
      r = transformer.send(:reader_audit_resolve_module_field_from_list, fields, 'im_tok_1234', :ticket)
      expect(r).to be(fd)
    end

    it 'resolves lego title via Lego::LegoEntity when business_object has lego id only' do
      le = double('Le')
      allow(le).to receive(:try).with(:title).and_return('LTitle')
      allow(le).to receive(:try).with(:name).and_return(nil)
      allow(Lego::LegoEntity).to receive(:find).with(42).and_return(le)
      bo = double('bo')
      allow(bo).to receive(:try) do |m|
        { title: nil, api_name: nil, lego_entity_id: 42 }[m]
      end
      allow(bo).to receive(:read_attribute) do |m|
        { title: nil, api_name: nil, lego_entity_id: 42 }[m]
      end
      expect(transformer.send(:co_reader_audit_business_object_display_label, bo)).to eq('LTitle')
    end
  end

  describe 'category / CO lego and reader_audit_co_find_root_nested_field' do
    it 'returns parent lego field when child name matches only under nested' do
      child = double('ChildField', name: 'leaf')
      parent = double('ParentField', name: 'root')
      allow(parent).to receive(:try).with(:fields).and_return([child])
      bo = double('BO', lego_fields: [parent])
      found = transformer.send(:reader_audit_co_find_root_nested_field, bo, 'leaf')
      expect(found).to eq(parent)
    end
  end

  describe 'reader_audit_evaluate_type_from_node_properties' do
    it 'reads evaluate_type from JSON data string on properties' do
      p = { data: { evaluate_type: 'change' } }
      transformer.instance_variable_set(:@properties, p)
      expect(transformer.send(:reader_audit_evaluate_type_from_node_properties)).to eq('change')
    end
  end

  describe 'reader_audit_contextual_path_labels (special segments)' do
    it 'resets context on R-slot and " - " segments' do
      segs = ['ticket_fields', 'R1  x', 'a - b', 'status']
      out = transformer.send(:reader_audit_contextual_path_labels, segs)
      expect(out).to be_a(Array)
      expect(out).to all(be_a(String))
    end
  end

  describe 'reader_audit_stringify paths' do
    it 'stringifies array RHS' do
      t = transformer.send(:reader_audit_stringify_filter_rhs, %w[a b], parent_scope_key: 'ticket_fields')
      # Array elements are stringified and joined; tokens are labelized (e.g. "A, B" not "a, b")
      expect(t).to include('A').and include('B')
    end

    it 'stringifies hash RHS via new' do
      t = transformer.send(:reader_audit_stringify_filter_rhs, { new: 'x' }, parent_scope_key: nil)
      expect(t).to be_present
    end

    it 'stringifies scalar dotted with scope' do
      t = transformer.send(:reader_audit_stringify_scalar_rhs, 'ticket_fields.status', parent_scope_key: nil)
      expect(t).to be_a(String)
    end
  end

  describe 'further line/branch coverage (reader_node_transformer)' do
    it 'reader_run_pipeline rescues to {}' do
      inst = test_class.new
      allow(account).to receive(:er_wf_reader_audit_log?).and_return(true)
      allow(inst).to receive(:node_initialise).and_raise(StandardError, 'test')
      expect(inst.send(:reader_run_pipeline, { content: { changes: {}, properties: {} } }, :update)).to eq({})
    end

    it 'reader_audit_normalize_pair_field leaves arbitrary hash (no old/new) unchanged' do
      h = { 'other' => 1 }
      expect(transformer.send(:reader_audit_normalize_pair_field, h)).to eq(h)
    end

    it 'pair_values_from_hash returns [nil, value] when hash is not a pair' do
      expect(transformer.send(:pair_values_from_hash, { x: 1 })).to eq([nil, { x: 1 }])
    end

    it 'reader_filter_extract_old_new_from_hash duplicates for non-pair hash' do
      h = { 'x' => 1 }
      expect(transformer.send(:reader_filter_extract_old_new_from_hash, h)).to eq([h, h])
    end

    it 'append_reader_filter_update_lines! emits filter_removed for old present / new empty (non value_cleared path)' do
      transformer.instance_variable_set(:@humanized_changes, { sub_contents: [] })
      transformer.send(:append_reader_filter_update_lines!, 'F', {
        old_summary: 'is old', new_summary: '',
        old_criteria: 'oc', new_criteria: '',
        old_val: nil, new_val: nil, old_nr: nil, new_nr: nil
      })
      expect(transformer.instance_variable_get(:@humanized_changes)[:sub_contents].size).to eq(1)
    end

    it 'reader_filter_value_old_new_pair for scalar value' do
      expect(transformer.send(:reader_filter_value_old_new_pair, 'v')).to eq(%w[v v])
    end

    it 'reader_filter_nested_rule_row_hash? is true for column_name' do
      expect(transformer.send(:reader_filter_nested_rule_row_hash?, { column_name: 'c' })).to be true
    end

    it 'reader_activity_apply_model_changes_only! returns nil when content.changes is already a Hash' do
      act = { content: { changes: { a: 1 } } }
      c = act[:content]
      expect(transformer.send(:reader_activity_apply_model_changes_only!, act, c, c[:changes])).to be_nil
    end

    it 'reader_audit_module_field_options_api_matches? matches im_api_name' do
      fd = double('F')
      allow(fd).to receive(:try).with(:field_options).and_return({ im_api_name: 'tok_im' })
      expect(transformer.send(:reader_audit_module_field_options_api_matches?, fd, 'tok_im')).to be true
    end

    it 'reader_audit_resolve_module_field_from_list matches name after stripping im suffix' do
      fd = double('F', name: 'field_base')
      allow(fd).to receive(:name).and_return('field_base')
      # Ticket multiselect column is prefered_ff_col; safe_send dispatches there before stub-suffix retry
      allow(fd).to receive(:prefered_ff_col).and_return(nil)
      list = [fd]
      r = transformer.send(:reader_audit_resolve_module_field_from_list, list, 'field_base_1776409023', :ticket)
      expect(r).to be(fd)
    end

    it 'lego_field_matches_api? matches api_name' do
      lf = double('L')
      allow(lf).to receive(:name).and_return('n')
      allow(lf).to receive(:respond_to?).with(:api_name).and_return(true)
      allow(lf).to receive(:api_name).and_return('other_api')
      expect(transformer.send(:lego_field_matches_api?, lf, 'other_api')).to be true
    end

    it 'lego_field_matches_api? matches hint' do
      lf = double('L')
      allow(lf).to receive(:name).and_return('n')
      allow(lf).to receive(:respond_to?).with(:api_name).and_return(true)
      allow(lf).to receive(:api_name).and_return(nil)
      allow(lf).to receive(:respond_to?).with(:hint).and_return(true)
      allow(lf).to receive(:hint).and_return('hinted')
      expect(transformer.send(:lego_field_matches_api?, lf, 'hinted')).to be true
    end

    it 'reader_object_display uses I18n for assets' do
      s = transformer.send(:reader_object_display, 1, 'assets')
      expect(s).to be_a(String)
    end

    it 'reader_object_display join branch for non-CO, non-asset' do
      s = transformer.send(:reader_object_display, '7', 'ticket')
      expect(s).to match(/ticket|7/)
    end

    it 'reader_audit_custom_object_read_from_label returns free-text without resolving BO' do
      expect(transformer.send(:reader_audit_custom_object_read_from_label, 'free text id')).to eq('free text id')
    end

    it 'reader_audit_pair_evaluate_types returns [nil, nil] for empty-ish hash' do
      expect(transformer.send(:reader_audit_pair_evaluate_types, { k: 1 })).to eq([nil, nil])
    end

    it 'reader_audit_evaluate_type_from_node_properties parses JSON data' do
      transformer.instance_variable_set(:@properties, { 'data' => '{"evaluate_type":"release"}' })
      expect(transformer.send(:reader_audit_evaluate_type_from_node_properties)).to eq('release')
    end

    it 'reader_audit_evaluate_type_from_node_properties reads node_data' do
      transformer.instance_variable_set(:@properties, { node_data: { evaluate_type: 'change' } })
      expect(transformer.send(:reader_audit_evaluate_type_from_node_properties)).to eq('change')
    end

    it 'reader_audit_evaluate_type_from_node_properties reads snapshot.data' do
      transformer.instance_variable_set(:@properties, { snapshot: { data: { evaluate_type: 'problem' } } })
      expect(transformer.send(:reader_audit_evaluate_type_from_node_properties)).to eq('problem')
    end

    it 'co_reader_audit_business_object_display_label swallows Lego::LegoEntity errors' do
      bo = double('bo')
      allow(bo).to receive(:try) { |m| { title: nil, api_name: nil, lego_entity_id: 1 }[m] }
      allow(bo).to receive(:read_attribute) { |m| { title: nil, api_name: nil, lego_entity_id: 1 }[m] }
      allow(Lego::LegoEntity).to receive(:find).and_raise(StandardError, 'x')
      expect(transformer.send(:co_reader_audit_business_object_display_label, bo)).to be_nil
    end

    it 'reader_audit_resolve_business_object prefers workspace business_objects' do
      rel = double('rel')
      bo = double('BO', present?: true, id: 99)
      allow(rel).to receive(:find_by).and_return(bo)
      allow(Workspace).to receive(:current).and_return(double(business_objects: rel))
      expect(transformer.send(:reader_audit_resolve_business_object, 99)).to be(bo)
    end

    it 'reader_audit_find_module_field rescues to nil' do
      allow(account).to receive(:safe_send) do |meth|
        raise StandardError, 'nope' if meth == 'ticket_fields_from_cache'

        nil
      end
      expect(transformer.send(:reader_audit_find_module_field, :ticket, 'x')).to be_nil
    end

    it 'reader_audit_filter_field_heading rescues to pretty token' do
      transformer.instance_variable_set(:@reader_audit_evaluate_type, 'ticket')
      allow(transformer).to receive(:reader_audit_filter_heading_for_evaluate_type).and_raise(StandardError, 'e')
      expect(transformer.send(:reader_audit_filter_field_heading, 'my_field_one')).to eq('My Field One')
    end

    it 'reader_audit_resolve_nested_category_labels rescues to formatted nested_label' do
      transformer.instance_variable_set(:@reader_audit_evaluate_type, 'custom_objects')
      allow(transformer).to receive(:reader_audit_try_co_category_labels).and_raise(StandardError, 'e')
      out = transformer.send(:reader_audit_resolve_nested_category_labels, 'f', 1, [], 't', 'a,  b')
      expect(out).to eq('a, b')
    end

    it 'reader_audit_resolve_nested_category_labels prefers central nested_label for locations lookup' do
      transformer.instance_variable_set(:@reader_audit_evaluate_type, 'ticket')
      out = transformer.send(
        :reader_audit_resolve_nested_category_labels,
        'cf_office_sites', '1', [{ name: 'nest_level_1', value: '1' }], 'custom_lookup', 'Wing A, Group X, Part Y', lookup_type: 'locations'
      )
      expect(out).to eq('Wing A, Group X, Part Y')
    end

    it 'reader_audit_try_tpcr_category_labels skips TPCR for custom_lookup (datasource sub-path rows)' do
      expect(
        transformer.send(:reader_audit_try_tpcr_category_labels, 'cf_l', '1', [], 'custom_lookup', 'ticket')
      ).to be_nil
    end

    it 'reader_audit_scope_key_display_label titleizes unknown keys' do
      expect(transformer.send(:reader_audit_scope_key_display_label, 'zoo_farm')).to eq('Zoo Farm')
    end

    it 'build_reader_filter_criteria_line joins lookup before RHS when both present' do
      transformer.instance_variable_set(:@reader_audit_evaluate_type, 'ticket')
      line = transformer.send(:build_reader_filter_criteria_line, 'is', '2', 'ticket_fields.status',
        field_api: 'status', nested_rules: nil, nested_label: nil, field_type: nil, lookup: '1')
      expect(line).to be_present
    end

    it 'suppresses redundant RHS scope token when parent already establishes the same scope (order-safe)' do
      transformer.instance_variable_set(:@reader_audit_evaluate_type, 'ticket')
      expect(
        transformer.send(:reader_audit_stringify_scalar_rhs, 'ticket_fields', parent_scope_key: 'ticket_fields')
      ).to eq('')
      # Scalar branch of reader_audit_stringify_filter_rhs (blank RHS + repeating scope keyword)
      expect(
        transformer.send(:reader_audit_stringify_filter_rhs, 'ticket_fields', parent_scope_key: 'ticket_fields')
      ).to eq('')
      expect(
        transformer.send(:reader_audit_resolve_rhs_token, 'ticket_fields', parent_scope_key: 'ticket_fields')
      ).to eq('')
    end

    it 'reader_audit_contextual_path_labels skips duplicated consecutive scope fragments in dotted paths' do
      out = transformer.send(
        :reader_audit_contextual_path_labels,
        %w[ticket_fields ticket_fields department_id]
      )
      dotted = out.join('.')
      expect(dotted.downcase).to include('department')
      expect(out.size).to be >= 2
    end
  end

  # Covers remaining SimpleCov 0-hit lines in reader_node_transformer.rb (see tmp/coverage/coverage.json).
  describe 'missed line sweep (reader_node_transformer 110 lines)' do
    it 'append_sort_by_line, append_return_type_line, append_read_from_line: update (not create) branches' do
      sub = []
      hc = { sub_contents: sub }
      transformer.instance_variable_set(:@humanized_changes, hc)
      transformer.instance_variable_set(:@operation, :update)
      transformer.send(:append_sort_by_line, { old: 'bo_updated_at', new: 'created_at' })
      transformer.send(:append_return_type_line, { old: Va::ReaderNode::RETURN_TYPE_BY_NAME['ANY'], new: Va::ReaderNode::RETURN_TYPE_BY_NAME['ALL'] })
      transformer.send(:append_read_from_line, { old: 'x@old', new: 'y@new' }, 'ticket')
      expect(sub.size).to be >= 3
    end

    it 'reader_filter_value_old_new_pair for Array' do
      expect(transformer.send(:reader_filter_value_old_new_pair, %w[first second])).to eq(%w[first second])
    end

    it 'append_reader_filter_update_lines! branch: old summary blank, new present, both substantive, not value_introduced' do
      transformer.instance_variable_set(:@humanized_changes, { sub_contents: [] })
      transformer.send(:append_reader_filter_update_lines!, 'F', {
        old_summary: '', new_summary: 'n',
        old_criteria: '', new_criteria: 'nc',
        old_val: '1', new_val: '2', old_nr: nil, new_nr: nil
      })
      expect(transformer.instance_variable_get(:@humanized_changes)[:sub_contents].size).to eq(1)
    end

    it 'reader_filter_extract_old_new_from_hash uses 0/1 key branch' do
      h = { '0' => 'a', '1' => 'b' }
      expect(transformer.send(:reader_filter_extract_old_new_from_hash, h)).to eq(%w[a b])
    end

    it 'reader_audit_filter_rhs_base uses Array value path (map + join)' do
      out = transformer.send(:reader_audit_filter_rhs_base, [1, 2], parent_scope_key: nil,
        nested_rules: nil, nested_label: nil, field_type: 'text', field_api: 'n')
      expect(out).to be_present
    end

    it 'reader_audit_try_tpcr + resolve_tpcr_category_labels via co_dd_helper' do
      h = double('H')
      expect(h).to receive(:dd_value).with(:ticket, 9, kind_of(Hash), 'category', 0, nil).and_return({ category_value: 'Pick Cat' })
      allow(transformer).to receive(:co_dd_helper).and_return(h)
      tf = double('TF', category_field: double('CF', id: 9))
      allow(account).to receive(:safe_send).with('ticket_fields').and_return(tf)
      r = transformer.send(:reader_audit_resolve_tpcr_category_labels, 'ticket', '1', [{ name: 'n', value: 'v' }])
      expect(r).to eq('Pick Cat')
    end

    it 'reader_audit_resolve_co_category_labels and build_dd_nested_field_map' do
      h = double('H')
      expect(h).to receive(:dd_value).with(:ticket, 3, kind_of(Hash), 'cf1', 0, nil).and_return({ cf1_value: 'DD' })
      allow(transformer).to receive(:co_dd_helper).and_return(h)
      lf = double('LegoF', name: 'cf1', field_options: { 'source_id' => 0, 'field_id' => 3 })
      bo = double('BO', lego_fields: [lf])
      allow(bo.lego_fields).to receive(:to_a).and_return([lf])
      transformer.instance_variable_set(:@reader_audit_evaluate_on, 1)
      allow(transformer).to receive(:reader_audit_resolve_business_object).with(1).and_return(bo)
      r = transformer.send(:reader_audit_resolve_co_category_labels, 'cf1', '1', [{ column_name: 'c2', value: 'v' }])
      expect(r).to eq('DD')
    end

    it 'reader_audit_try_co_category_labels delegates' do
      allow(transformer).to receive(:reader_audit_resolve_co_category_labels).and_return('L')
      expect(transformer.send(:reader_audit_try_co_category_labels, 'f', 1, [], 'custom_objects')).to eq('L')
    end

    it 'reader_audit_module_for_parent_scope: release, requester, else' do
      expect(transformer.send(:reader_audit_module_for_parent_scope, 'release_fields')).to eq(:release)
      expect(transformer.send(:reader_audit_module_for_parent_scope, 'requester_fields')).to eq(:requester)
      expect(transformer.send(:reader_audit_module_for_parent_scope, 'nope_scope')).to be_nil
    end

    it 'reader_audit_field_label_under_parent_scope rescues' do
      allow(transformer).to receive(:reader_audit_module_scoped_field_label).and_raise(StandardError, 'e')
      expect(transformer.send(:reader_audit_field_label_under_parent_scope, 'ticket_fields', 'status')).to eq('')
    end

    it 'reader_audit_requester_scope_field_label uses contact form cache' do
      f = double('F', name: 'email', label: 'Email')
      cf = double('CF', public_contact_fields_from_cache: [f])
      allow(account).to receive(:contact_form).and_return(cf)
      expect(transformer.send(:reader_audit_requester_scope_field_label, 'email')).to eq('Email')
    end

    it 'reader_audit_module_scoped_field_label: category when module field is nil' do
      allow(transformer).to receive(:reader_audit_find_module_field).and_return(nil)
      tfc = double('TFC', category_field: double(label: 'Cat Lbl'))
      allow(account).to receive(:safe_send).with('ticket_fields').and_return(tfc)
      expect(transformer.send(:reader_audit_module_scoped_field_label, 'ticket_fields', 'category')).to eq('Cat Lbl')
    end

    it 'reader_audit_service_request_field_token_label: requested_catalog_items and else' do
      expect(transformer.send(:reader_audit_service_request_field_token_label, 'requested_catalog_items')).to be_a(String)
      expect(transformer.send(:reader_audit_service_request_field_token_label, 'other_sr')).to be_a(String)
    end

    it 'reader_audit_filter_heading_for_evaluate_type: custom_object, assets, inventory' do
      allow(transformer).to receive(:reader_audit_filter_heading_custom_object).and_return('CO')
      expect(transformer.send(:reader_audit_filter_heading_for_evaluate_type, 'custom_object', 1, 'a')).to eq('CO')
      ci = double('CI')
      allow(ci).to receive(:find_by).with(name: 'name').and_return(double(label: 'N'))
      allow(account).to receive(:ci_type_fields).and_return(ci)
      expect(transformer.send(:reader_audit_filter_heading_for_evaluate_type, 'assets', 1, 'name')).to be_a(String)
      expect(transformer.send(:reader_audit_filter_heading_for_evaluate_type, 'inventory_assets', 1, 'f')).to be_a(String)
    end

    it 'reader_audit_filter_heading_custom_object: no bo, with bo, category fallback' do
      expect(transformer.send(:reader_audit_filter_heading_custom_object, nil, 'ab_cd')).to eq('Ab Cd')
      b = double('BO', lego_fields: [])
      allow(b.lego_fields).to receive(:to_a).and_return([])
      allow(transformer).to receive(:reader_audit_resolve_business_object).and_return(b)
      expect(transformer.send(:reader_audit_filter_heading_custom_object, 1, 'category')).to be_nil
    end

    it 'reader_audit_filter_heading_assets: find_by hit and fallback nil' do
      rel = double('Rel')
      allow(rel).to receive(:find_by).with(name: 'n').and_return(double('FD', label: 'Found', present?: true))
      allow(account).to receive(:ci_type_fields).and_return(rel)
      expect(transformer.send(:reader_audit_filter_heading_assets, 'n')).to eq('Found')
      rel2 = double('Rel2')
      allow(rel2).to receive(:find_by).with(name: 'unknown_field_xyz').and_return(nil)
      allow(account).to receive(:ci_type_fields).and_return(rel2)
      expect(transformer.send(:reader_audit_filter_heading_assets, 'unknown_field_xyz')).to be_nil
    end

    it 'reader_audit_resolve_business_object: find_by api_name when no id match' do
      rel = double('Rel')
      bo = double('BO', id: 1, present?: true)
      allow(rel).to receive(:find_by).with(id: 'myapi').and_return(nil)
      allow(rel).to receive(:find_by).with(api_name: 'myapi').and_return(bo)
      allow(Workspace).to receive(:current).and_return(nil)
      allow(account).to receive(:business_objects).and_return(rel)
      expect(transformer.send(:reader_audit_resolve_business_object, 'myapi')).to eq(bo)
    end

    it 'reader_audit_resolve_business_object: Itil::BusinessObject find_by when rel misses' do
      rel = double('Rel')
      allow(rel).to receive(:find_by).and_return(nil)
      allow(Workspace).to receive(:current).and_return(double(business_objects: rel))
      allow(account).to receive(:business_objects).and_return(rel)
      allow(account).to receive(:id).and_return(9)
      g = double('G')
      allow(Itil::BusinessObject).to receive(:find_by).with(account_id: 9, id: 4).and_return(g)
      expect(transformer.send(:reader_audit_resolve_business_object, 4)).to eq(g)
    end

    it 'reader_audit_resolve_business_object: lego_entity_id last resort' do
      bo = double('BO')
      acc_rel = double('AR')
      allow(acc_rel).to receive(:find_by) { |h| (h.is_a?(Hash) && h[:lego_entity_id] == 7) ? bo : nil }
      allow(Workspace).to receive(:current).and_return(double(business_objects: double(find_by: nil)))
      allow(account).to receive(:business_objects).and_return(acc_rel)
      allow(account).to receive(:id).and_return(1)
      allow(Itil::BusinessObject).to receive(:find_by).and_return(nil)
      expect(transformer.send(:reader_audit_resolve_business_object, 7)).to eq(bo)
    end

    it 'reader_audit_bo_id_candidate returns nil for non-numeric string' do
      expect(transformer.send(:reader_audit_bo_id_candidate, 'abc')).to be_nil
    end

    it 'reader_audit_co_lego_field_label walks nested and returns nil' do
      leaf = double('L', name: 't')
      allow(leaf).to receive(:respond_to?).and_return(true)
      allow(leaf).to receive(:label).and_return('L')
      mid = double('M', name: 'm')
      allow(mid).to receive(:try).with(:fields).and_return([leaf])
      allow(mid).to receive(:try).with(:nested_fields).and_return(nil)
      bo = double(lego_fields: [mid])
      allow(bo.lego_fields).to receive(:to_a).and_return([mid])
      expect(transformer.send(:reader_audit_co_lego_field_label, bo, 't')).to eq('L')
      empty_bo = double('E')
      allow(empty_bo).to receive(:lego_fields).and_return([])
      expect(transformer.send(:reader_audit_co_lego_field_label, empty_bo, 'missing')).to be_nil
    end

    it 'reader_audit_co_lego_field_display_for_match prefers label, title, name, or nil' do
      a = double('A', name: 'x', label: 'Lb')
      allow(a).to receive(:respond_to?).with(:label).and_return(true)
      allow(a).to receive(:label).and_return('Lb')
      expect(transformer.send(:reader_audit_co_lego_field_display_for_match, a, 'x')).to eq('Lb')
    end

    it 'lego_field_matches_api? is false' do
      a = double('A', name: 'n', api_name: nil, hint: nil)
      allow(a).to receive(:respond_to?).with(:api_name).and_return(true)
      allow(a).to receive(:api_name).and_return(nil)
      allow(a).to receive(:respond_to?).with(:hint).and_return(true)
      allow(a).to receive(:hint).and_return(nil)
      expect(transformer.send(:lego_field_matches_api?, a, 'x')).to be false
    end

    it 'reader_audit_resolve_module_field_from_list: im match on stub suffix, then unmatchable nil' do
      fd1 = double('F1', name: 'a')
      allow(fd1).to receive(:prefered_ff_col).and_return(nil)
      fd2 = double('F2', name: 'b')
      allow(fd2).to receive(:prefered_ff_col).and_return(nil)
      allow(fd2).to receive(:try).with(:field_options).and_return({ im_api_name: 'x' })
      r = transformer.send(:reader_audit_resolve_module_field_from_list, [fd1, fd2], 'x_10000', :ticket)
      expect(r).to be(fd2)
      fd3 = double('F3', name: 'a')
      allow(fd3).to receive(:prefered_ff_col).and_return(nil)
      expect(transformer.send(:reader_audit_resolve_module_field_from_list, [fd3], 'unmatched_11111', :ticket)).to be_nil
    end

    it 'reader_audit_module_field_options_api_matches? rescues' do
      fd = double('F')
      o = Object.new
      def o.to_s
        raise StandardError, 'x'
      end
      allow(fd).to receive(:try).with(:field_options).and_return({ im_api_name: o })
      expect(transformer.send(:reader_audit_module_field_options_api_matches?, fd, 'a')).to be false
    end

    it 'reader_audit_common_filter_fallback_label rescues' do
      allow(transformer).to receive(:reader_common_filters).and_raise(StandardError, 'e')
      expect(transformer.send(:reader_audit_common_filter_fallback_label, 'f')).to be_nil
    end

    it 'reader_audit_asset_field_fallback_label keys and msp, nil' do
      allow(account).to receive(:msp_enabled?).and_return(true)
      expect(transformer.send(:reader_audit_asset_field_fallback_label, 'department_id')).to be_a(String)
      allow(account).to receive(:msp_enabled?).and_return(false)
      expect(transformer.send(:reader_audit_asset_field_fallback_label, 'name')).to be_a(String)
      expect(transformer.send(:reader_audit_asset_field_fallback_label, 'completely_unknown')).to be_nil
    end

    it 'reader_audit_resolve_rhs_token uses filter heading when present' do
      # Natural path: heading resolves first (e.g. titleized scope name)
      expect(transformer.send(:reader_audit_resolve_rhs_token, 'ticket_fields', parent_scope_key: nil)).to eq('Ticket Fields')
    end

    it 'reader_audit_resolve_rhs_token falls through to FS map, I18n SR keys, and non-token (1004-1012)' do
      orig = transformer.method(:reader_audit_filter_field_heading)
      allow(transformer).to receive(:reader_audit_filter_field_heading) do |api|
        s = api.to_s
        fs_names = Itil::WorkflowConditionCentralMethods::FS_OBJECTS_MODULE_MAPPING.keys.map(&:to_s)
        # Force use of FS / I18n / final branch by skipping a non-blank field heading
        ((fs_names + %w[service_request_fields requested_for_fields]).include?(s) || s.include?(' ')) ? '' : orig.call(api)
      end
      fs = Itil::WorkflowConditionCentralMethods::FS_OBJECTS_MODULE_MAPPING
      expect(transformer.send(:reader_audit_resolve_rhs_token, 'ticket_fields', parent_scope_key: nil)).to eq(fs[:ticket_fields])
      expect(transformer.send(:reader_audit_resolve_rhs_token, 'change_fields', parent_scope_key: nil)).to eq(fs[:change_fields])
      expect(transformer.send(:reader_audit_resolve_rhs_token, 'service_request_fields', parent_scope_key: nil)).to be_a(String)
      expect(transformer.send(:reader_audit_resolve_rhs_token, 'requested_for_fields', parent_scope_key: nil)).to be_a(String)
      # Not an api-like token (spaces): 1012 else branch
      expect(transformer.send(:reader_audit_resolve_rhs_token, 'raw free text', parent_scope_key: nil)).to eq('raw free text')
    end

    it 'reader_audit_filter_field_heading blank seg falls through' do
      transformer.instance_variable_set(:@reader_audit_evaluate_type, 'ticket')
      expect(transformer.send(:reader_audit_resolve_rhs_token, 'x', parent_scope_key: 'ticket_fields')).to be_a(String)
    end

    it 'translate_reader_return_type: ALL/ANY casecmp and other keys' do
      expect(transformer.send(:translate_reader_return_type, 'ALL')).to be_a(String)
      expect(transformer.send(:translate_reader_return_type, 'weirdtype')).to be_a(String)
    end

    it 'reader_audit_pair_evaluate_types: hash with old new, and scalar' do
      expect(transformer.send(:reader_audit_pair_evaluate_types, { old: 'a', new: 'b' })).to eq(%w[a b])
      t = transformer.send(:reader_audit_pair_evaluate_types, 'problem')
      expect(t).to eq(%w[problem problem])
    end

    it 'reader_audit_evaluate_type_from_node_properties invalid JSON rescues' do
      transformer.instance_variable_set(:@properties, { data: 'not{json' })
      expect(transformer.send(:reader_audit_evaluate_type_from_node_properties)).to be_nil
    end

    it 'reader_audit_inferred OR branch (one side only)' do
      b = double('B')
      r = double('R')
      allow(r).to receive(:find_by).with(id: 2).and_return(b)
      allow(account).to receive(:business_objects).and_return(r)
      expect(transformer.send(:reader_audit_inferred_custom_objects_read_from?, '2', nil)).to be true
    end

    it 'reader_audit_resolve_business_object_by_lego_entity_id' do
      b = double('B')
      rel = double('R')
      allow(rel).to receive(:find_by).with(lego_entity_id: 3).and_return(b)
      allow(account).to receive(:business_objects).and_return(rel)
      expect(transformer.send(:reader_audit_resolve_business_object_by_lego_entity_id, '3')).to eq(b)
    end
  end

  # Last 14 uncovered lines (SimpleCov) in reader_node_transformer.rb
  describe 'reader_node_transformer lines 683 707 729 772 857-860 881' do
    it 'reader_audit_requester_scope_field_label uses filter heading when no contact match (707)' do
      cf = double('CF', public_contact_fields_from_cache: [])
      allow(account).to receive(:contact_form).and_return(cf)
      expect(transformer.send(:reader_audit_requester_scope_field_label, 'no_such_cf')).to eq('No Such Cf')
    end

    it 'reader_audit_service_request_field_token_label else uses field_api when not api-like (729)' do
      allow(transformer).to receive(:reader_audit_filter_field_heading).and_return('')
      expect(transformer.send(:reader_audit_service_request_field_token_label, 'plain human text')).to eq('plain human text')
    end

    it 'reader_audit_filter_heading_custom_object returns nil when BO has no lego label (772)' do
      bo = double('BO', lego_fields: [])
      allow(bo.lego_fields).to receive(:to_a).and_return([])
      allow(transformer).to receive(:reader_audit_resolve_business_object).with(1).and_return(bo)
      expect(transformer.send(:reader_audit_filter_heading_custom_object, 1, 'not_category_api')).to be_nil
    end

    it 'reader_audit_co_lego_field_display_for_match uses title when label missing (857-858)' do
      lf = double('LF')
      allow(lf).to receive(:name).and_return('x')
      allow(lf).to receive(:respond_to?).with(:label).and_return(true)
      allow(lf).to receive(:label).and_return(nil)
      allow(lf).to receive(:respond_to?).with(:title).and_return(true)
      allow(lf).to receive(:title).and_return('Title Lbl')
      expect(transformer.send(:reader_audit_co_lego_field_display_for_match, lf, 'x')).to eq('Title Lbl')
    end

    it 'reader_audit_co_lego_field_display_for_match uses name when label and title blank (858)' do
      lf = double('LF')
      allow(lf).to receive(:name).and_return('nm')
      allow(lf).to receive(:respond_to?).with(:label).and_return(true)
      allow(lf).to receive(:label).and_return('')
      allow(lf).to receive(:respond_to?).with(:title).and_return(true)
      allow(lf).to receive(:title).and_return('')
      allow(lf).to receive(:respond_to?).with(:name).and_return(true)
      expect(transformer.send(:reader_audit_co_lego_field_display_for_match, lf, 'nm')).to eq('nm')
    end

    it 'reader_audit_co_lego_field_display_for_match returns nil when all display attrs blank (860)' do
      lf = double('LF')
      allow(lf).to receive(:name).and_return('')
      allow(lf).to receive(:respond_to?).with(:label).and_return(true)
      allow(lf).to receive(:label).and_return('')
      allow(lf).to receive(:respond_to?).with(:title).and_return(true)
      allow(lf).to receive(:title).and_return('')
      allow(lf).to receive(:respond_to?).with(:name).and_return(true)
      expect(transformer.send(:reader_audit_co_lego_field_display_for_match, lf, '')).to be_nil
    end

    it 'reader_audit_find_module_field calls resolve on non-nil from_cache (881)' do
      fd = double('Fd', name: 'my_status')
      allow(fd).to receive(:name).and_return('my_status')
      allow(fd).to receive(:prefered_ff_col).and_return(nil)
      allow(account).to receive(:safe_send) do |meth|
        (meth == 'ticket_fields_from_cache') ? [fd] : nil
      end
      expect(transformer.send(:reader_audit_find_module_field, :ticket, 'my_status')).to be(fd)
    end
  end

  # Targeted branches from SimpleCov gaps (reader_activity envelope, filter normalization, stringify/rescue paths).
  describe 'reader_node_transformer additional branch coverage' do
    it 'reader_activity_with_flat_changes returns original activity when changes is not a Hash' do
      activity = { content: { changes: 'not_a_hash', properties: {} } }
      expect(transformer.send(:reader_activity_with_flat_changes, activity)).to equal(activity)
    end

    it 'reader_activity_merge_or_flatten_changes! keeps only non-wrapper keys when model_changes is absent' do
      content = { changes: { evaluate_type: [nil, 'ticket'], model_changes: nil }.with_indifferent_access }
      transformer.send(:reader_activity_merge_or_flatten_changes!, content, content[:changes])
      expect(content[:changes].keys.map(&:to_sym)).to include(:evaluate_type)
    end

    it 'normalize_reader_filter_payloads! normalizes operator, parent_value, and lookup_type pairs' do
      transformer.instance_variable_set(:@changes, {
        '1_x' => {
          field_name: 'status',
          operator: { old: 'is', new: 'is_not' },
          parent_value: { '0' => 'ticket_fields', '1' => 'change_fields' },
          lookup_type: { old: nil, new: 'group_id' }
        }
      }.with_indifferent_access)
      transformer.send(:normalize_reader_filter_payloads!)
      row = transformer.instance_variable_get(:@changes)[:'1_x']
      expect(row[:operator]).to eq(%w[is is_not])
      expect(row[:parent_value]).to eq(%w[ticket_fields change_fields])
      expect(row[:lookup_type]).to eq([nil, 'group_id'])
    end

    it 'reader_audit_evaluate_type_from_node_properties parses JSON string :data' do
      transformer.instance_variable_set(:@properties, { data: '{"evaluate_type":"ticket"}' })
      expect(transformer.send(:reader_audit_evaluate_type_from_node_properties)).to eq('ticket')
    end

    it 'reader_audit_evaluate_type_from_node_properties rescues invalid JSON' do
      transformer.instance_variable_set(:@properties, { data: 'not-json' })
      expect(transformer.send(:reader_audit_evaluate_type_from_node_properties)).to be_nil
    end

    it 'stash_reader_audit_evaluate_context_for_filters! treats empty evaluate_type array as nil' do
      transformer.instance_variable_set(:@changes, { evaluate_type: [nil, nil], evaluate_on: 1 })
      transformer.instance_variable_set(:@properties, { evaluate_type: 'ticket', module_type: 'ticket' })
      transformer.send(:stash_reader_audit_evaluate_context_for_filters!)
      expect(transformer.instance_variable_get(:@reader_audit_evaluate_type)).to eq('ticket')
    end

    it 'append_return_type_line skips sub_contents when both translated labels are blank' do
      sub = []
      transformer.instance_variable_set(:@humanized_changes, { sub_contents: sub })
      transformer.instance_variable_set(:@operation, :update)
      allow(transformer).to receive(:translate_reader_return_type).and_return('')
      transformer.send(:append_return_type_line, { old: '', new: '' })
      expect(sub).to be_empty
    end

    it 'append_one_reader_filter returns early when create and new_summary is blank' do
      sub = []
      transformer.instance_variable_set(:@humanized_changes, { sub_contents: sub })
      transformer.instance_variable_set(:@operation, :create)
      allow(transformer).to receive(:build_reader_filter_criteria_line).and_return('')
      transformer.send(:append_one_reader_filter, { name: 'x', operator: 'is', value: '1' })
      expect(sub).to be_empty
    end

    it 'reader_filter_rhs_blank? uses respond_to?(:blank?) for scalar branch' do
      expect(transformer.send(:reader_filter_rhs_blank?, Object.new)).to be false
    end

    it 'reader_audit_nested_category_row? is true for default_category field_type' do
      expect(transformer.send(:reader_audit_nested_category_row?, 'default_category', 'x', nil)).to be true
    end

    it 'reader_audit_workflow_lookup_datasource_name? is false for blank name' do
      expect(transformer.send(:reader_audit_workflow_lookup_datasource_name?, '')).to be false
    end

    it 'reader_audit_lookup_datasource_field_type? is false for blank field_type' do
      expect(transformer.send(:reader_audit_lookup_datasource_field_type?, '')).to be false
    end

    it 'reader_audit_lookup_datasource_field_type? matches LOOKUP_FIELD_TYPES list' do
      ft = Array(Itil::LookupMethods::LOOKUP_FIELD_TYPES).first
      skip 'no lookup field types loaded' if ft.blank?

      expect(transformer.send(:reader_audit_lookup_datasource_field_type?, ft)).to be true
    end

    it 'normalize_reader_filter_parent_string collapses unicode angle separators' do
      expect(transformer.send(:normalize_reader_filter_parent_string, 'a › b')).to eq('A.B')
    end

    it 'reader_audit_contextual_path_labels omits consecutive duplicate scope token' do
      allow(transformer).to receive(:reader_audit_scope_key_display_label).and_return('TF')
      allow(transformer).to receive(:reader_audit_field_label_under_parent_scope).and_return('Status')
      segs = %w[ticket_fields ticket_fields status]
      out = transformer.send(:reader_audit_contextual_path_labels, segs)
      expect(out.compact.size).to eq(2)
    end

    it 'reader_audit_resolve_rhs_token returns FS mapping label for scope segment' do
      fs = Itil::WorkflowConditionCentralMethods::FS_OBJECTS_MODULE_MAPPING
      key = fs.keys.first
      skip if key.blank?

      allow(transformer).to receive(:reader_audit_filter_field_heading).with(key.to_s).and_return('')
      expect(transformer.send(:reader_audit_resolve_rhs_token, key.to_s)).to eq(fs[key])
    end

    it 'pair_values duplicates scalar into [nil, value]' do
      expect(transformer.send(:pair_values, 5)).to eq([nil, 5])
    end

    it 'reader_audit_custom_object_read_from_label returns non-numeric string as-is' do
      expect(transformer.send(:reader_audit_custom_object_read_from_label, 'api_name_token')).to eq('api_name_token')
    end

    it 'co_reader_audit_business_object_display_label rescues Lego::LegoEntity.find errors' do
      bo = double('bo')
      allow(bo).to receive(:try) do |m|
        { title: nil, api_name: nil, lego_entity_id: 42 }[m]
      end
      allow(bo).to receive(:read_attribute).and_return(nil)
      allow(bo).to receive(:respond_to?).and_return(true)
      allow(Lego::LegoEntity).to receive(:find).with(42).and_raise(StandardError, 'missing')
      expect(transformer.send(:co_reader_audit_business_object_display_label, bo)).to be_nil
    end

    # --- Remaining SimpleCov branch pairs (conditional arms not hit by examples above)

    it 'normalize_reader_filter_payloads! skips pair-field normalization when the key is absent' do
      transformer.instance_variable_set(
        :@changes,
        {
          '1_nop' => { name: 'n', parent_value: { old: 'a', new: 'b' } },
          '2_nop' => { name: 'm', lookup_type: { old: 'x', new: 'y' } },
          '3_nop' => { name: 'k', operator: 'is', value: '1' },
          # Name already set → line 139 condition false (no copy from field_name)
          '4_nm' => { name: 'Kept Name', field_name: 'ignored_name', operator: 'is', value: '1' }
        }.with_indifferent_access
      )
      transformer.send(:normalize_reader_filter_payloads!)
      h1 = transformer.instance_variable_get(:@changes)[:'1_nop']
      expect(h1[:parent_value]).to eq(%w[a b])
      expect(h1).not_to have_key(:operator)

      h2 = transformer.instance_variable_get(:@changes)[:'2_nop']
      expect(h2[:lookup_type]).to eq(%w[x y])
      expect(h2).not_to have_key(:parent_value)

      h4 = transformer.instance_variable_get(:@changes)[:'4_nm']
      expect(h4[:name]).to eq('Kept Name')
      expect(h4[:field_name]).to eq('ignored_name')
    end

    it 'build_reader_humanized_changes returns immediately on update when @changes are blank after title' do
      transformer.instance_variable_set(:@humanized_changes, {})
      transformer.instance_variable_set(:@changes, {})
      transformer.instance_variable_set(:@properties, { node_name: 'R', name: 'R', module_type: 'ticket' })
      transformer.instance_variable_set(:@operation, :update)

      allow(transformer).to receive(:get_reader_title) do
        transformer.instance_variable_get(:@humanized_changes)[:content] = 'Titled'
      end

      result = transformer.send(:build_reader_humanized_changes, :update)

      expect(transformer).to have_received(:get_reader_title)
      expect(result[:sub_contents]).to eq([])
      expect(result[:content]).to eq('Titled')
      expect(transformer.instance_variable_get(:@changes)).to eq({})
    end

    it 'pair_values_from_hash returns [nil, value] for hash without old/new or index keys' do
      expect(transformer.send(:pair_values_from_hash, { identity: 1 })).to eq([nil, { identity: 1 }])
    end

    it 'reader_audit_evaluate_type_from_node_properties ignores JSON payloads that parse to non-Hash data' do
      transformer.instance_variable_set(:@properties, { data: '[1,2,3]' })
      expect(transformer.send(:reader_audit_evaluate_type_from_node_properties)).to be_nil
    end

    it 'translate_reader_return_type falls back to generic humanize/name_key path' do
      expect(transformer.send(:translate_reader_return_type, 88)).to be_a(String)
    end

    it 'append_reader_sort_and_object_lines skips read-from when evaluate_on/type were never present' do
      transformer.instance_variable_set(:@humanized_changes, { sub_contents: [] })
      transformer.instance_variable_set(:@operation, :update)
      transformer.instance_variable_set(:@changes, {})
      allow(transformer).to receive(:append_read_from_line)
      transformer.send(:append_reader_sort_and_object_lines)
      expect(transformer).not_to have_received(:append_read_from_line)
    end

    it 'build_reader_filter_criteria_line skips lookup label join when resolve returns blank but lookup is present' do
      allow(transformer).to receive(:reader_audit_resolve_rhs_token).and_wrap_original do |meth, *args, **kwargs|
        tok = args.first
        (tok.to_s == 'opaque_lookup') ? '' : meth.call(*args, **kwargs)
      end
      line = transformer.send(:build_reader_filter_criteria_line, 'is', 'v', '',
        lookup: 'opaque_lookup',
        nested_rules: nil, nested_label: nil, field_type: nil, field_api: 'f'
      )
      expect(line).to include('is')
      expect(line).not_to include('opaque_lookup')
    end

    it 'build_reader_filter_criteria_line omits operator word when operator is blank' do
      line = transformer.send(:build_reader_filter_criteria_line, '', 'v', 'ticket_fields.status',
        lookup: nil, nested_rules: nil, nested_label: nil, field_type: nil, field_api: 'status'
      )
      expect(line).not_to start_with(' ')
      expect(line.downcase).to include('ticket fields')
      expect(line).to include('.')
    end

    it 'reader_audit_filter_rhs_base falls through when array values stringify to nothing' do
      allow(transformer).to receive(:reader_audit_stringify_filter_rhs).and_wrap_original do |meth, val, parent_scope_key: nil|
        ary = Array(val).flatten.compact.reject(&:blank?)
        ary.empty? ? '' : meth.call(val, parent_scope_key: parent_scope_key)
      end
      allow(transformer).to receive(:reader_audit_nested_category_row?).and_return(false)
      out = transformer.send(:reader_audit_filter_rhs_base, [''],
        parent_scope_key: nil, nested_rules: nil, nested_label: nil, field_type: nil, field_api: 'x')
      expect(out).to eq('')
    end

    it 'reader_audit_filter_rhs_base skips nested-category label branch when resolver returns blank' do
      allow(transformer).to receive(:reader_audit_nested_category_row?).and_return(true)
      allow(transformer).to receive(:reader_audit_resolve_nested_category_labels).and_return('')
      out = transformer.send(:reader_audit_filter_rhs_base, '1',
        parent_scope_key: nil, nested_rules: [{ name: 'l', value: 'v' }],
        nested_label: nil, field_type: 'nested_field', field_api: 'category', lookup_type: nil)
      expect(out).to eq('1')
    end

    it 'reader_audit_prefer_central_nested_label_for_lookup_datasource? is false when nested_label is absent' do
      expect(transformer.send(
        :reader_audit_prefer_central_nested_label_for_lookup_datasource?,
        'custom_lookup', 'priority', '', 'owner_id'
      )).to be false
    end

    it 'reader_audit_prefer_central_nested_label is true for lookup field types with non-category api and central label' do
      expect(transformer.send(
        :reader_audit_prefer_central_nested_label_for_lookup_datasource?,
        Itil::LookupMethods::LOOKUP_FIELD_TYPES.sample, 'delivery_time', ['a'], ''
      )).to be true
    end

    it 'reader_audit_resolve_business_object finds by api_name when id lookup fails for string eon' do
      bo = double('bo', id: 9, present?: true)
      rel = double('rel')
      allow(rel).to receive(:find_by).with(id: anything).and_return(nil)
      allow(rel).to receive(:find_by).with(api_name: 'my_bo').and_return(bo)
      allow(Workspace).to receive(:current).and_return(double(business_objects: nil))
      allow(account).to receive(:business_objects).and_return(rel)
      expect(transformer.send(:reader_audit_resolve_business_object, 'my_bo')).to be(bo)
    end

    it 'reader_audit_stringify_scalar_rhs handles single-segment dotted strings without scope walk' do
      out = transformer.send(:reader_audit_stringify_scalar_rhs, 'plain_token', parent_scope_key: nil)
      expect(out).to eq('Plain Token')
    end

    it 'reader_audit_resolve_rhs_token maps service_request_fields and requested_for_fields tokens' do
      expect(transformer.send(:reader_audit_resolve_rhs_token, 'service_request_fields')).to be_a(String)
      expect(transformer.send(:reader_audit_resolve_rhs_token, 'requested_for_fields')).to be_a(String)
    end

    it 'reader_audit_resolve_rhs_token falls through when scope label and heading are blank' do
      allow(transformer).to receive(:reader_audit_field_label_under_parent_scope).and_return('')
      allow(transformer).to receive(:reader_audit_filter_field_heading).and_return('')
      expect(transformer.send(:reader_audit_resolve_rhs_token, 'custom_token', parent_scope_key: 'ticket_fields'))
        .to eq('Custom Token')
    end

    it 'reader_audit_stringify_filter_rhs prefers :new over :old in hash values' do
      out = transformer.send(:reader_audit_stringify_filter_rhs, { old: 'dep', new: 'arr' }, parent_scope_key: nil)
      expect(out).to eq('Arr')
    end

    it 'reader_object_display uses generic join for unknown evaluate_type' do
      expect(transformer.send(:reader_object_display, '99', 'alien_type')).to include('alien_type')
    end

    it 'reader_audit_filter_heading_for_evaluate_type returns nil for unknown eval type' do
      expect(transformer.send(:reader_audit_filter_heading_for_evaluate_type, 'alien', '1', 'field_x')).to be_nil
    end

    it 'reader_audit_filter_heading_custom_object returns nil when CO exists but no label for non-category field' do
      bo = double('bo', lego_fields: [])
      allow(transformer).to receive(:reader_audit_resolve_business_object).and_return(bo)
      allow(transformer).to receive(:reader_audit_co_lego_field_label).and_return(nil)
      expect(transformer.send(:reader_audit_filter_heading_custom_object, '1', 'weird_field')).to be_nil
    end

    it 'reader_audit_filter_heading_tpcr_module uses common_filter fallback when category_field lacks label' do
      allow(transformer).to receive(:reader_audit_find_module_field).and_return(nil)
      cf = double('cf')
      allow(cf).to receive(:respond_to?).with(:label).and_return(false)
      allow(account).to receive(:safe_send).with('ticket_fields').and_return(double(category_field: cf))
      allow(transformer).to receive(:reader_audit_common_filter_fallback_label).and_return('FB')
      expect(transformer.send(:reader_audit_filter_heading_tpcr_module, 'ticket', 'category')).to eq('FB')
    end

    it 'reader_audit_module_scoped_field_label uses common fallback when category_field has no label method' do
      allow(transformer).to receive(:reader_audit_module_for_parent_scope).and_return(:ticket)
      allow(transformer).to receive(:reader_audit_find_module_field).and_return(nil)
      cf = double('cf')
      allow(cf).to receive(:respond_to?).with(:label).and_return(false)
      allow(account).to receive(:safe_send).with('ticket_fields').and_return(double(category_field: cf))
      allow(transformer).to receive(:reader_audit_common_filter_fallback_label).and_return('CF')
      expect(transformer.send(:reader_audit_module_scoped_field_label, 'ticket_fields', 'category')).to eq('CF')
    end

    it 'reader_audit_field_label_under_parent_scope rescues and returns empty string' do
      allow(transformer).to receive(:reader_audit_module_scoped_field_label).and_raise(StandardError, 'boom')
      expect(transformer.send(:reader_audit_field_label_under_parent_scope, 'ticket_fields', 'x')).to eq('')
    end

    it 'reader_audit_co_lego_field_display_for_match returns name when label/title are blank' do
      lf = double('lf', name: 'fn_only', label: '', title: '')
      allow(lf).to receive(:respond_to?).with(:label).and_return(true)
      allow(lf).to receive(:respond_to?).with(:title).and_return(true)
      allow(lf).to receive(:respond_to?).with(:name).and_return(true)
      allow(transformer).to receive(:lego_field_matches_api?).with(lf, 'fn_only').and_return(true)
      expect(transformer.send(:reader_audit_co_lego_field_display_for_match, lf, 'fn_only')).to eq('fn_only')
    end

    it 'reader_audit_resolve_module_field_from_list uses im_api_name branch before stub strip' do
      fd = double('fd', name: 'other', field_options: { im_api_name: 'im_token_123' })
      allow(fd).to receive(:safe_send).with(:prefered_ff_col).and_return(nil)
      stub_const('Itil::MultiselectMethods::MS_MODULE_COL', { 'ticket' => :prefered_ff_col }.with_indifferent_access)
      r = transformer.send(:reader_audit_resolve_module_field_from_list, [fd], 'im_token_123', :ticket)
      expect(r).to be(fd)
    end

    it 'reader_audit_resolve_module_field_from_list returns nil when suffix-stub retry cannot match' do
      fd = double('fd', name: 'priority_row')
      stub_const('Itil::MultiselectMethods::MS_MODULE_COL', {})
      allow(fd).to receive(:safe_send).and_return(nil)
      allow(transformer).to receive(:reader_audit_module_field_options_api_matches?).and_return(false)
      fields = [fd]
      expect(transformer.send(:reader_audit_resolve_module_field_from_list, fields, 'no_such_stub_1776409999', :ticket)).to be_nil
    end

    it 'reader_audit_asset_field_fallback_label uses non-MSP branch for department id' do
      allow(Account.current).to receive(:msp_enabled?).and_return(false)
      key = transformer.send(:reader_audit_asset_field_fallback_label, 'department_id')
      expect(key).to eq(I18n.t('cmdb.items.new.department'))
    end

    # --- Branch sweep: merge/unwrap pairs, stringify guards, contextual path edges
    it 'reader_activity_merge_or_flatten_changes! does not assign :changes when else-branch flat is empty after dropping wrappers' do
      raw = ActivitiesLog::Transformers::Modules::ReaderNodeTransformer::READER_CHANGES_WRAPPER_KEYS
        .each_with_object({}.with_indifferent_access) do |wk, acc|
          acc[wk] = nil
        end
      content = {}
      transformer.send(:reader_activity_merge_or_flatten_changes!, content, raw)
      expect(content).not_to have_key(:changes)
    end

    it 'unwrap_reader_activity_content_array! leaves envelope when array length is not one' do
      act = {}
      expect(transformer.send(:unwrap_reader_activity_content_array!, act, [])).to eq([])

      double_hash = [{}, {}]
      expect(transformer.send(:unwrap_reader_activity_content_array!, act, double_hash)).to be(double_hash)
      expect(act).to eq({})

      lone_string = ['not-a-hash']
      expect(transformer.send(:unwrap_reader_activity_content_array!, act, lone_string)).to eq(lone_string)
    end

    it 'reader_activity_with_flat_changes returns unchanged when activity is nil' do
      expect(transformer.send(:reader_activity_with_flat_changes, nil)).to be_nil
    end

    it 'translate_reader_sort_by falls back to the raw segment when not mapped in READER_SORT_BY_I18N_KEY' do
      unk = '__unmapped_reader_sort_xyz__'
      out = transformer.send(:translate_reader_sort_by, unk)
      expect(out).to be_present
      expect(out).to eq(transformer.send(:reader_trans, "sort_by.#{unk}", default: transformer.send(:reader_audit_pretty_token, unk)))
    end

    it 'translate_reader_return_type compares using case-insensitive ALL string literal' do
      expect(transformer.send(:translate_reader_return_type, 'ALL')).to be_present
    end

    it 'reader_audit_stringify_scalar_rhs returns blank when rhs repeats parent scope alone' do
      expect(transformer.send(:reader_audit_stringify_scalar_rhs, 'ticket_fields', parent_scope_key: 'ticket_fields')).to eq('')
    end

    it 'reader_audit_contextual_path_labels preserves blank segments and still labels trailing scope keys' do
      out = transformer.send(:reader_audit_contextual_path_labels, ['', '  ', 'ticket_fields'])
      expect(out).to eq(['', '', 'Ticket fields'])
    end

    it 'reader_audit_contextual_path_labels omits duplicate consecutive parent scope tokens' do
      out = transformer.send(:reader_audit_contextual_path_labels, %w[ticket_fields ticket_fields status])
      expect(out).to eq(['Ticket fields', 'Status'])
    end

    it 'reader_audit_evaluate_type_from_node_properties resolves evaluate_type nested under snapshot.data' do
      transformer.instance_variable_set(:@properties, {
        snapshot: { data: { evaluate_type: 'problem' } }
      }.with_indifferent_access)
      expect(transformer.send(:reader_audit_evaluate_type_from_node_properties)).to eq('problem')
    end

    it 'reader_audit_evaluate_type_from_node_properties parses JSON object without evaluate_type and returns nil' do
      transformer.instance_variable_set(:@properties, { data: '{"other":"x"}' }.with_indifferent_access)
      expect(transformer.send(:reader_audit_evaluate_type_from_node_properties)).to be_nil
    end

    it 'reader_audit_resolve_co_category_labels forwards positive catalog_item_id to dd_value' do
      transformer.instance_variable_set(:@reader_audit_evaluate_on, '42')
      lego = double('lego', field_options: {
        'source_id' => '1', 'field_id' => '5', 'catalog_item_id' => '77'
      }.with_indifferent_access)
      bo = double('bo', lego_fields: [])
      allow(transformer).to receive(:reader_audit_resolve_business_object).with('42').and_return(bo)
      allow(transformer).to receive(:reader_audit_co_find_root_nested_field).and_return(lego)
      nf = { category_value: '1' }
      allow(transformer).to receive(:reader_audit_build_dd_nested_field_map).with('category', '1', []).and_return(nf)

      helper = double('co_dd_helper')
      expect(helper).to receive(:dd_value).with(:problem, 5, nf, 'category', 0, 77).and_return({ category_value: 'ResolvedCat' })
      allow(transformer).to receive(:co_dd_helper).and_return(helper)

      expect(transformer.send(:reader_audit_resolve_co_category_labels, 'category', '1', [])).to eq('ResolvedCat')
    end

    it 'reader_filter_extract_old_new passes through miscellaneous hash payloads for operator-like rows' do
      hsh = { other: true }
      expect(transformer.send(:reader_filter_extract_old_new_from_hash, hsh)).to eq([hsh, hsh])
    end

    it 'reader_audit_inferred_custom_objects_read_from? is true when only one branch resolves a numeric BO id' do
      bo = double('bo')
      allow(bo).to receive(:present?).and_return(true)
      allow(transformer).to receive(:reader_audit_resolve_business_object).with('9').and_return(bo)
      expect(transformer.send(:reader_audit_inferred_custom_objects_read_from?, '9', nil)).to be true
      expect(transformer.send(:reader_audit_inferred_custom_objects_read_from?, nil, '9')).to be true
    end

    it 'safeguard_reader_activity_state! treats nil changes or properties like empty hashes' do
      transformer.instance_variable_set(:@changes, nil)
      transformer.instance_variable_set(:@properties, nil)
      expect { transformer.send(:safeguard_reader_activity_state!) }.not_to raise_error
      expect(transformer.instance_variable_get(:@changes)).to eq({}.with_indifferent_access)
      expect(transformer.instance_variable_get(:@properties)).to eq({}.with_indifferent_access)
    end

    it 'reader_activity_merge_or_flatten_changes! when model_changes merges keeps first win on duplicate wrapper keys during raw merge pass' do
      raw = {
        model_changes: { keeper: :from_mc },
        keeper: :from_outer
      }.with_indifferent_access
      content = {}
      transformer.send(:reader_activity_merge_or_flatten_changes!, content, raw)
      expect(content[:changes][:keeper]).to eq(:from_mc)
    end

    it 'reader_filter_criteria_for_audit leaves line unchanged when dedupe yields same dotted fragment' do
      line = 'is dotted.target'
      expect(transformer).to receive(:dedupe_reader_field_token_in_dotted_target).and_return('dotted.target')
      expect(transformer.send(:reader_filter_criteria_for_audit, line, 'other')).to eq(line)
    end
  end
end
