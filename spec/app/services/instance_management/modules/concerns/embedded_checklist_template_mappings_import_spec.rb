# frozen_string_literal: true

require 'rails_helper'

RSpec.describe InstanceManagement::Modules::Concerns::EmbeddedChecklistTemplateMappingsImport, type: :unit do
  let(:checklist_mod_key) do
    InstanceManagement::InternalInstanceConfig::Constants::CHECKLIST_TEMPLATE_MODULE_CONFIG.to_s
  end

  let(:host_class) do
    Class.new do
      include InstanceManagement::Modules::Concerns::EmbeddedChecklistTemplateMappingsImport

      attr_accessor :resolved_values

      def initialize
        @resolved_values = {}
      end

      # Accept arbitrary kwargs (e.g. workspace_api_name:) so call-sites can
      # pass resolver flags without breaking the host stub.
      def resolve(mod, api_name, **_opts)
        @resolved_values.dig(mod.to_s, api_name)
      end
    end
  end

  let(:host)    { host_class.new }
  let(:item)    { double('item', id: 101, display_id: 21, workspace_id: 2) }
  let(:account) { double('Account', esm_agent_checklist?: true) }

  let(:existing_target_rows) { [] }
  let(:service_success)       { true }
  let(:service_error_message) { nil }
  let(:posted)                { { kwargs: nil, count: 0 } }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(Workspace).to receive(:current).and_return(double('Workspace', api_name: 'hr'))

    allow(TaskManagement::Service).to receive(:fetch_checklist_template_mappings) do
      { 'checklist_template_mappings' => existing_target_rows }
    end

    allow(TaskManagement::Service).to receive(:new) do |**kwargs|
      posted[:kwargs] = kwargs
      posted[:count] += 1
      double('svc', call: double('result', success?: service_success, error_message: service_error_message))
    end
  end

  # ─────────────────────────────────────────────────────────────────────────
  # Helpers
  # ─────────────────────────────────────────────────────────────────────────
  def import(mappings)
    host.send(:apply_embedded_checklist_template_mappings_import!, item, mappings)
  end

  def with_template(api_name, id)
    host.resolved_values[checklist_mod_key] ||= {}
    host.resolved_values[checklist_mod_key][api_name] = id
  end

  def with_resolved(mod, mapping)
    host.resolved_values[mod.to_s] = (host.resolved_values[mod.to_s] || {}).merge(mapping)
  end

  def posted_rows
    posted.dig(:kwargs, :checklist_template_mappings) || []
  end

  def posted_first
    posted_rows.first || {}
  end

  # ─────────────────────────────────────────────────────────────────────────
  # Guards / no-op cases
  # ─────────────────────────────────────────────────────────────────────────
  describe 'guards' do
    it 'returns nil and does not call task-service when esm_agent_checklist? is false' do
      allow(account).to receive(:esm_agent_checklist?).and_return(false)
      expect(import([{ 'checklist_template_api_name' => 'x' }])).to be_nil
      expect(posted[:count]).to eq(0)
    end

    it 'returns nil and does not call task-service when embedded_mappings is nil' do
      expect(import(nil)).to be_nil
      expect(posted[:count]).to eq(0)
    end

    it 'does not call task-service when payload is empty AND target has no existing mappings' do
      import([])
      expect(posted[:count]).to eq(0)
    end

    it 'silently skips rows with blank or nil checklist_template_api_name' do
      import([
        { 'checklist_template_api_name' => '' },
        { 'checklist_template_api_name' => nil }
      ])
      expect(posted[:count]).to eq(0)
    end

    it 'reads workspace_api_name from Workspace.current (nil-safe)' do
      allow(Workspace).to receive(:current).and_return(nil)
      with_template('tpl_a', 'CLT-1')
      expect { import([{ 'checklist_template_api_name' => 'tpl_a', 'mapping_type' => 'static' }]) }
        .not_to raise_error
      expect(posted[:count]).to eq(1)
    end
  end

  # ─────────────────────────────────────────────────────────────────────────
  # Template resolution failures
  # ─────────────────────────────────────────────────────────────────────────
  describe 'template resolution failures' do
    it 'raises when the template api_name cannot be resolved to an id' do
      expect do
        import([{ 'checklist_template_api_name' => 'missing_tpl' }])
      end.to raise_error(
        RuntimeError,
        /ChecklistTemplateConfiguration not resolvable for api_name="missing_tpl".*id=101.*display_id=21/
      )
    end

    context 'when task-service rejects the bulk write' do
      let(:service_success)       { false }
      let(:service_error_message) { 'bad request' }

      it 'raises ImportValidationException carrying the error message' do
        with_template('tpl_a', 'CLT-1')
        expect do
          import([{ 'checklist_template_api_name' => 'tpl_a', 'mapping_type' => 'static' }])
        end.to raise_error(
          InstanceManagement::Exceptions::ImportValidationException,
          /task-service rejected sync.*bad request/
        )
      end
    end

    context 'when fetching existing target mappings fails' do
      before do
        allow(TaskManagement::Service).to receive(:fetch_checklist_template_mappings)
          .and_raise(TaskManagement::Service::ChecklistMappingsError.new('boom'))
      end

      it 'raises ImportValidationException and does NOT post any bulk operation' do
        with_template('tpl_a', 'CLT-1')
        expect do
          import([{ 'checklist_template_api_name' => 'tpl_a', 'mapping_type' => 'static' }])
        end.to raise_error(
          InstanceManagement::Exceptions::ImportValidationException,
          /could not fetch existing mappings.*id=101.*display_id=21.*boom/
        )
        expect(posted[:count]).to eq(0)
      end
    end
  end

  # ─────────────────────────────────────────────────────────────────────────
  # Create-row construction (mapping_type, position, conditions, no api_name leak)
  # ─────────────────────────────────────────────────────────────────────────
  describe 'create row construction' do
    before { with_template('tpl_a', 'CLT-1') }

    it 'sets the resolved checklist_template_id, checklistable_type and checklistable_id' do
      import([{ 'checklist_template_api_name' => 'tpl_a', 'mapping_type' => 'static' }])
      expect(posted_first).to include(
        'checklist_template_id' => 'CLT-1',
        'checklistable_type'    => 'catalog_item',
        'checklistable_id'      => item.id,
        'mapping_type'          => 'static'
      )
    end

    it 'defaults mapping_type to dynamic when omitted on the source row' do
      import([{ 'checklist_template_api_name' => 'tpl_a' }])
      expect(posted_first['mapping_type']).to eq('dynamic')
    end

    it 'includes position when present on the source row' do
      import([{ 'checklist_template_api_name' => 'tpl_a', 'mapping_type' => 'dynamic', 'position' => 3 }])
      expect(posted_first['position']).to eq(3)
    end

    it 'omits the position key when blank on the source row' do
      import([{ 'checklist_template_api_name' => 'tpl_a', 'mapping_type' => 'static' }])
      expect(posted_first).not_to have_key('position')
    end

    it 'omits the conditions key when conditions is blank on the source row' do
      import([{ 'checklist_template_api_name' => 'tpl_a', 'mapping_type' => 'static' }])
      expect(posted_first).not_to have_key('conditions')
    end

    it 'parses conditions when given as a JSON string on the source row' do
      import([{
        'checklist_template_api_name' => 'tpl_a',
        'mapping_type' => 'dynamic',
        'conditions' => '{"all":[{"name":"department","operator":"is_empty","value":null}]}'
      }])
      expect(posted_first['conditions']).to eq(
        'all' => [{ 'name' => 'department', 'operator' => 'is_empty', 'value' => nil }]
      )
    end

    it 'does not leak the source row.api_name into the task-service payload' do
      import([{ 'checklist_template_api_name' => 'tpl_a', 'mapping_type' => 'static', 'api_name' => 'my_mapping' }])
      expect(posted_first).not_to have_key('api_name')
    end
  end

  # ─────────────────────────────────────────────────────────────────────────
  # Input shape normalisation (single hash vs array, multiple rows)
  # ─────────────────────────────────────────────────────────────────────────
  describe 'input shape' do
    before do
      with_template('tpl_a', 'CLT-1')
      with_template('tpl_b', 'CLT-2')
    end

    it 'accepts a single hash and processes it as a one-element array' do
      import({ 'checklist_template_api_name' => 'tpl_a', 'mapping_type' => 'static' })
      expect(posted_rows.length).to eq(1)
    end

    it 'iterates an array, posting one create per resolvable row and skipping blank rows' do
      import([
        { 'checklist_template_api_name' => 'tpl_a', 'mapping_type' => 'static' },
        { 'checklist_template_api_name' => '' },
        { 'checklist_template_api_name' => 'tpl_b', 'mapping_type' => 'dynamic' }
      ])
      expect(posted_rows.map { |r| r['checklist_template_id'] }).to eq(%w[CLT-1 CLT-2])
    end
  end

  # ─────────────────────────────────────────────────────────────────────────
  # Condition resolution (im_ref / native lookups / custom user fields)
  # ─────────────────────────────────────────────────────────────────────────
  describe 'condition resolution' do
    let(:contact_field) { instance_double('ContactField', id: 42, name: 'cf_date01') }
    let(:contact_fields_relation) { double('all_contact_fields') }

    before do
      with_template('tpl_a', 'CLT-1')
      allow(account).to receive(:all_contact_fields).and_return(contact_fields_relation)
      allow(contact_fields_relation).to receive(:index_by).and_return(42 => contact_field)
    end

    def import_condition(rule)
      import([{
        'checklist_template_api_name' => 'tpl_a',
        'mapping_type' => 'dynamic',
        'conditions'   => { 'all' => [rule] }
      }])
      posted_first.dig('conditions', 'all', 0)
    end

    context 'native lookup im_ref values' do
      it 'resolves a single im_ref value for native department' do
        with_resolved(:DepartmentConfiguration, 'payroll' => 99)
        out = import_condition(
          'name' => 'department', 'operator' => 'is', 'evaluate_on' => 'requester',
          'value' => { 'im_ref' => { 'module_type' => 'DepartmentConfiguration', 'api_name' => 'payroll' } }
        )
        expect(out['value']).to eq(99)
        expect(out['name']).to  eq('department')
      end

      it 'resolves an array of im_ref values for the includes operator' do
        with_resolved(:DepartmentConfiguration, 'a' => 1, 'b' => 2)
        out = import_condition(
          'name' => 'department', 'operator' => 'includes', 'evaluate_on' => 'requester',
          'value' => [
            { 'im_ref' => { 'module_type' => 'DepartmentConfiguration', 'api_name' => 'a' } },
            { 'im_ref' => { 'module_type' => 'DepartmentConfiguration', 'api_name' => 'b' } }
          ]
        )
        expect(out['value']).to eq([1, 2])
      end

      it 'resolves location_id im_ref against LocationConfiguration' do
        with_resolved(:LocationConfiguration, 'australia' => 42)
        out = import_condition(
          'name' => 'location_id', 'operator' => 'is', 'evaluate_on' => 'requester',
          'value' => { 'im_ref' => { 'module_type' => 'LocationConfiguration',
                                     'api_name' => 'australia', 'workspace_api_name' => 'it:it' } }
        )
        expect(out['value']).to eq(42)
        expect(out['name']).to  eq('location_id')
      end

      it 'resolves reporting_manager im_ref against UserConfiguration' do
        with_resolved(:UserConfiguration, 'rm_user' => 11)
        out = import_condition(
          'name' => 'reporting_manager', 'operator' => 'is', 'evaluate_on' => 'requester',
          'value' => { 'im_ref' => { 'module_type' => 'UserConfiguration', 'api_name' => 'rm_user' } }
        )
        expect(out['value']).to eq(11)
      end

      # Regression: native lookups (location_id / department / reporting_manager) often also exist
      # as UserFieldConfiguration rows. Earlier the cf_* branch ran first and short-circuited
      # im_ref resolution, so the bulk POST carried raw {im_ref:{...}} hashes and task-service
      # 422'd with "Value is required for each condition".
      it 'resolves native im_ref even when a UserFieldConfiguration row also resolves the same key' do
        with_resolved(:UserFieldConfiguration, 'location_id' => 777) # would claim it if branch order was wrong
        with_resolved(:LocationConfiguration, 'australia' => 42)
        out = import_condition(
          'name' => 'location_id', 'operator' => 'is', 'evaluate_on' => 'requester',
          'value' => { 'im_ref' => { 'module_type' => 'LocationConfiguration',
                                     'api_name' => 'australia', 'workspace_api_name' => 'it:it' } }
        )
        expect(out['value']).to eq(42)
        expect(out['name']).to  eq('location_id') # name must NOT be rewritten via the cf_* branch
      end
    end

    context 'custom user field name swap (cf_*)' do
      it 'rewrites rule[name] to the sandbox-local ContactField#name when UserFieldConfiguration resolves' do
        with_resolved(:UserFieldConfiguration, 'test_date' => 42)
        out = import_condition(
          'name' => 'test_date', 'operator' => 'is', 'evaluate_on' => 'requester',
          'value' => '2026-04-24', 'field_type' => 'date'
        )
        expect(out['name']).to  eq('cf_date01')
        expect(out['value']).to eq('2026-04-24')
      end

      it 'leaves the rule unchanged when UserFieldConfiguration does not resolve the api_name' do
        with_resolved(:UserFieldConfiguration, {})
        out = import_condition('name' => 'unknown_field', 'operator' => 'is', 'value' => 7)
        expect(out['name']).to  eq('unknown_field')
        expect(out['value']).to eq(7)
      end

      it 'leaves the rule unchanged when no local contact field matches the resolved id' do
        allow(contact_fields_relation).to receive(:index_by).and_return({})
        with_resolved(:UserFieldConfiguration, 'test_date' => 99)
        out = import_condition('name' => 'test_date', 'operator' => 'is', 'value' => 'v')
        expect(out['name']).to eq('test_date')
      end

      it 'memoises account.all_contact_fields.index_by across multiple rows in the same import' do
        with_resolved(:UserFieldConfiguration, 'a' => 42, 'b' => 42)
        expect(contact_fields_relation).to receive(:index_by).once.and_return(42 => contact_field)

        import([{
          'checklist_template_api_name' => 'tpl_a',
          'mapping_type' => 'dynamic',
          'conditions' => { 'all' => [
            { 'name' => 'a', 'operator' => 'is', 'value' => 'x' },
            { 'name' => 'b', 'operator' => 'is', 'value' => 'y' }
          ] }
        }])
      end
    end

    context 'short-circuits and pass-through rules' do
      it 'leaves rules with operators that do not carry an im_ref value untouched' do
        out = import_condition('name' => 'department', 'operator' => 'is_empty', 'value' => nil)
        expect(out['value']).to be_nil
      end

      it 'leaves rules whose name is blank untouched' do
        out = import_condition('name' => '', 'operator' => 'is', 'value' => 1)
        expect(out['value']).to eq(1)
      end

      it 'leaves rules whose name is unknown untouched' do
        out = import_condition('name' => 'priority', 'operator' => 'is', 'value' => 3)
        expect(out['value']).to eq(3)
      end

      it 'leaves hash values without an im_ref key untouched' do
        out = import_condition(
          'name' => 'department', 'operator' => 'is', 'evaluate_on' => 'requester',
          'value' => { 'other' => 'data' }
        )
        expect(out['value']).to eq('other' => 'data')
      end

      it 'returns scalar values unchanged for a native lookup rule (no im_ref wrapper)' do
        out = import_condition(
          'name' => 'department', 'operator' => 'is', 'evaluate_on' => 'requester',
          'value' => 5
        )
        expect(out['value']).to eq(5)
      end

      it 'returns scalar values inside an array unchanged for a native lookup rule' do
        out = import_condition(
          'name' => 'department', 'operator' => 'includes', 'evaluate_on' => 'requester',
          'value' => [5, 'literal']
        )
        expect(out['value']).to eq([5, 'literal'])
      end

      it 'processes both all and any keys in the same conditions hash' do
        with_resolved(:DepartmentConfiguration, 'a' => 1, 'b' => 2)
        import([{
          'checklist_template_api_name' => 'tpl_a',
          'mapping_type' => 'dynamic',
          'conditions' => {
            'all' => [{ 'name' => 'department', 'operator' => 'is', 'evaluate_on' => 'requester',
                        'value' => { 'im_ref' => { 'module_type' => 'DepartmentConfiguration', 'api_name' => 'a' } } }],
            'any' => [{ 'name' => 'department', 'operator' => 'is', 'evaluate_on' => 'requester',
                        'value' => { 'im_ref' => { 'module_type' => 'DepartmentConfiguration', 'api_name' => 'b' } } }]
          }
        }])
        expect(posted_first.dig('conditions', 'all', 0, 'value')).to eq(1)
        expect(posted_first.dig('conditions', 'any', 0, 'value')).to eq(2)
      end

      it 'is resilient to non-array all/any values and non-hash entries inside a rules array' do
        expect do
          import([{
            'checklist_template_api_name' => 'tpl_a',
            'mapping_type' => 'dynamic',
            'conditions' => { 'all' => 'not_an_array', 'any' => ['not_a_hash', 42] }
          }])
        end.not_to raise_error
      end

      it 'is a no-op when conditions parses to a JSON array (non-Hash) and posts the row without conditions' do
        with_template('tpl_a', 'CLT-1')
        expect do
          import([{
            'checklist_template_api_name' => 'tpl_a',
            'mapping_type' => 'dynamic',
            'conditions' => '[1,2,3]'
          }])
        end.not_to raise_error
        expect(posted_first['checklist_template_id']).to eq('CLT-1')
        expect(posted_first['conditions']).to eq([1, 2, 3])
      end

      it 'is a no-op when conditions parses to a JSON scalar string' do
        with_template('tpl_a', 'CLT-1')
        expect do
          import([{
            'checklist_template_api_name' => 'tpl_a',
            'mapping_type' => 'dynamic',
            'conditions' => '"just a string"'
          }])
        end.not_to raise_error
        expect(posted_first['conditions']).to eq('just a string')
      end
    end

    context 'NOT_TRANSFORMED_MARK passthrough' do
      it 'strips the mark from a cf_* rule name and skips resolve entirely' do
        allow(host).to receive(:resolve).and_call_original

        out = import_condition(
          'name' => ::InstanceManagement::Utils.apply_not_transformed_mark('cf_gone'),
          'operator' => 'is', 'evaluate_on' => 'requester', 'value' => 'whatever'
        )
        expect(out['name']).to eq('cf_gone')
        expect(out['value']).to eq('whatever')
        expect(host).not_to have_received(:resolve).with(:UserFieldConfiguration, anything)
      end

      it 'strips the mark from a marked scalar lookup value (department) and passes the raw id through' do
        out = import_condition(
          'name' => 'department', 'operator' => 'is', 'evaluate_on' => 'requester',
          'value' => ::InstanceManagement::Utils.apply_not_transformed_mark('999')
        )
        expect(out['value']).to eq('999')
        expect(out['name']).to eq('department')
      end

      it 'strips the mark from a marked location_id value' do
        out = import_condition(
          'name' => 'location_id', 'operator' => 'is', 'evaluate_on' => 'requester',
          'value' => ::InstanceManagement::Utils.apply_not_transformed_mark('7')
        )
        expect(out['value']).to eq('7')
      end

      it 'strips the mark from a marked reporting_manager value' do
        out = import_condition(
          'name' => 'reporting_manager', 'operator' => 'is', 'evaluate_on' => 'requested_for',
          'value' => ::InstanceManagement::Utils.apply_not_transformed_mark('12')
        )
        expect(out['value']).to eq('12')
      end

      it 'strips the mark from each marked id in an array value while still resolving unmarked im_refs' do
        with_resolved(:DepartmentConfiguration, 'dept_b' => 2)
        out = import_condition(
          'name' => 'department', 'operator' => 'in', 'evaluate_on' => 'requester',
          'value' => [
            ::InstanceManagement::Utils.apply_not_transformed_mark('100'),
            { 'im_ref' => { 'module_type' => 'DepartmentConfiguration', 'api_name' => 'dept_b' } }
          ]
        )
        expect(out['value']).to eq(['100', 2])
      end

      # Regression: the marker passthrough must NOT regress the unmarked path.
      # An unmarked cf_* whose dependency is missing on the target should still
      # be sent through resolve (which is what surfaces the missing-dependency
      # signal upstream); the importer itself just leaves rule['name'] as-is
      # when resolve returns blank, and the row is forwarded to task-service.
      it 'still hits resolve for an UNMARKED cf_* and forwards the raw name when target has no record' do
        with_template('tpl_a', 'CLT-1')
        allow(host).to receive(:resolve).and_call_original

        expect do
          import([{
            'checklist_template_api_name' => 'tpl_a',
            'mapping_type' => 'dynamic',
            'conditions' => { 'all' => [
              { 'name' => 'cf_only_on_source', 'operator' => 'is', 'value' => 'x' }
            ] }
          }])
        end.not_to raise_error

        expect(host).to have_received(:resolve).with(:UserFieldConfiguration, 'cf_only_on_source')
        expect(posted_rows.length).to eq(1)
        expect(posted_first.dig('conditions', 'all', 0, 'name')).to eq('cf_only_on_source')
      end

      # Counter-test: with the SAME api_name but marked on export, the row
      # makes it through to task-service with the raw name preserved.
      it 'posts the row with the raw cf_* name when the rule name carries the mark' do
        with_template('tpl_a', 'CLT-1')

        import([{
          'checklist_template_api_name' => 'tpl_a',
          'mapping_type' => 'dynamic',
          'conditions' => { 'all' => [
            { 'name' => ::InstanceManagement::Utils.apply_not_transformed_mark('cf_only_on_source'),
              'operator' => 'is', 'value' => 'x' }
          ] }
        }])

        expect(posted_rows.length).to eq(1)
        expect(posted_first.dig('conditions', 'all', 0, 'name')).to eq('cf_only_on_source')
        expect(posted_first.dig('conditions', 'all', 0, 'value')).to eq('x')
      end
    end

    context 'im_ref atom-level errors' do
      it 'raises when an im_ref hash is missing api_name' do
        expect do
          import_condition(
            'name' => 'department', 'operator' => 'is', 'evaluate_on' => 'requester',
            'value' => { 'im_ref' => { 'module_type' => 'DepartmentConfiguration' } }
          )
        end.to raise_error(RuntimeError, /im_ref missing api_name for field=department row=0/)
      end

      it 'raises when resolve returns blank for an im_ref' do
        expect do
          import_condition(
            'name' => 'department', 'operator' => 'is', 'evaluate_on' => 'requester',
            'value' => { 'im_ref' => { 'module_type' => 'DepartmentConfiguration', 'api_name' => 'missing' } }
          )
        end.to raise_error(
          RuntimeError,
          /could not resolve DepartmentConfiguration api_name="missing" for condition field=department/
        )
      end

      it 'falls back to module_type derived from the rule name when im_ref omits it' do
        with_resolved(:DepartmentConfiguration, 'dept_b' => 88)
        out = import_condition(
          'name' => 'department', 'operator' => 'is', 'evaluate_on' => 'requester',
          'value' => { 'im_ref' => { 'api_name' => 'dept_b' } }
        )
        expect(out['value']).to eq(88)
      end
    end
  end

  # ─────────────────────────────────────────────────────────────────────────
  # Replace semantics: destroys for target-only mappings, defensive filtering
  # ─────────────────────────────────────────────────────────────────────────
  describe 'replace semantics (destroys)' do
    it 'sends a single _destroy when payload is empty and the target has one mapping' do
      let_existing([{ 'id' => 'CLTM-7', 'checklist_template_id' => 'CLT-2' }])
      import([])
      expect(posted_rows).to eq([
        { 'id' => 'CLTM-7', '_destroy' => true, 'checklistable_type' => 'catalog_item' }
      ])
    end

    it 'sends a create for the payload template and a _destroy for the target-only template' do
      with_template('tpl_a', 'CLT-1')
      let_existing([
        { 'id' => 'CLTM-1', 'checklist_template_id' => 'CLT-1' }, # kept
        { 'id' => 'CLTM-9', 'checklist_template_id' => 'CLT-9' }  # destroyed
      ])
      import([{ 'checklist_template_api_name' => 'tpl_a', 'mapping_type' => 'static' }])

      expect(posted_rows.length).to eq(2)
      expect(posted_rows.first).to include('checklist_template_id' => 'CLT-1')
      expect(posted_rows.last).to eq(
        'id' => 'CLTM-9', '_destroy' => true, 'checklistable_type' => 'catalog_item'
      )
    end

    it 'ignores non-Hash entries and rows with blank id / blank template_id when generating destroys' do
      let_existing([
        'garbage-string',
        nil,
        { 'id' => '',       'checklist_template_id' => 'CLT-2' },
        { 'id' => 'CLTM-3', 'checklist_template_id' => '' },
        { 'id' => 'CLTM-9', 'checklist_template_id' => 'CLT-9' }
      ])
      import([])
      expect(posted_rows).to eq([
        { 'id' => 'CLTM-9', '_destroy' => true, 'checklistable_type' => 'catalog_item' }
      ])
    end

    it 'tolerates a nil response and a missing checklist_template_mappings key from task-service' do
      allow(TaskManagement::Service).to receive(:fetch_checklist_template_mappings).and_return(nil)
      import([])
      expect(posted[:count]).to eq(0)

      allow(TaskManagement::Service).to receive(:fetch_checklist_template_mappings).and_return({})
      import([])
      expect(posted[:count]).to eq(0)
    end

    it 'accepts a symbol-keyed response shape from task-service' do
      allow(TaskManagement::Service).to receive(:fetch_checklist_template_mappings).and_return(
        checklist_template_mappings: [{ 'id' => 'CLTM-7', 'checklist_template_id' => 'CLT-9' }]
      )
      import([])
      expect(posted_rows.length).to eq(1)
      expect(posted_first).to include('id' => 'CLTM-7', '_destroy' => true)
    end

    # Override the default existing_target_rows let with a per-example list. RSpec doesn't allow
    # nested let definitions inside it-blocks, so we mutate via a tiny helper instead.
    def let_existing(rows)
      allow(TaskManagement::Service).to receive(:fetch_checklist_template_mappings).and_return(
        'checklist_template_mappings' => rows
      )
    end
  end

  describe 'missing custom user field on target' do
    let(:contact_field) { instance_double('ContactField', id: 42, name: 'cf_date01') }
    let(:contact_fields_relation) { double('all_contact_fields') }

    before do
      allow(account).to receive(:all_contact_fields).and_return(contact_fields_relation)
      allow(contact_fields_relation).to receive(:index_by).and_return(42 => contact_field)
    end

    it 'posts the row with the raw cf_* name when the field is missing on target (no rewrite, no raise)' do
      with_template('tpl_a', 'CLT-1')

      expect do
        import([{
          'checklist_template_api_name' => 'tpl_a',
          'mapping_type' => 'dynamic',
          'conditions'   => { 'all' => [{ 'name' => 'cf_missing', 'operator' => 'is', 'value' => 'x' }] }
        }])
      end.not_to raise_error

      expect(posted_rows.length).to eq(1)
      expect(posted_first.dig('conditions', 'all', 0, 'name')).to eq('cf_missing')
      expect(posted_first.dig('conditions', 'all', 0, 'value')).to eq('x')
    end

    it 'still resolves and rewrites the name when the field IS present on target' do
      with_template('tpl_a', 'CLT-1')
      with_resolved(:UserFieldConfiguration, 'test_date' => 42)

      import([{
        'checklist_template_api_name' => 'tpl_a',
        'mapping_type' => 'dynamic',
        'conditions'   => { 'all' => [{ 'name' => 'test_date', 'operator' => 'is', 'value' => '2026-04-24' }] }
      }])

      expect(posted_first.dig('conditions', 'all', 0, 'name')).to eq('cf_date01')
    end

    it 'leaves other resolvable rows untouched while forwarding the missing-cf row unchanged' do
      with_template('tpl_a', 'CLT-1')
      with_template('tpl_b', 'CLT-2')
      with_resolved(:UserFieldConfiguration, 'test_date' => 42)

      import([
        { 'checklist_template_api_name' => 'tpl_a',
          'mapping_type' => 'dynamic',
          'conditions'   => { 'all' => [{ 'name' => 'cf_missing', 'operator' => 'is', 'value' => 'x' }] } },
        { 'checklist_template_api_name' => 'tpl_b',
          'mapping_type' => 'dynamic',
          'conditions'   => { 'all' => [{ 'name' => 'test_date', 'operator' => 'is', 'value' => '2026-04-24' }] } }
      ])

      expect(posted_rows.length).to eq(2)
      expect(posted_rows[0].dig('conditions', 'all', 0, 'name')).to eq('cf_missing') # raw, unresolved
      expect(posted_rows[1].dig('conditions', 'all', 0, 'name')).to eq('cf_date01')   # rewritten
    end

    it 'propagates MissingDependencyException raised by resolve without swallowing it' do
      # Configuration#resolve raises MissingDependencyException in selective_sync
      # mode when the cf_* api_name is missing on target. This concern intentionally
      # does not add a rescue around resolve, so the exception is allowed to bubble
      # up to the framework — locked here so we don't accidentally start swallowing
      # it inside this concern.
      with_template('tpl_a', 'CLT-1')
      allow(host).to receive(:resolve).and_call_original
      allow(host).to receive(:resolve)
        .with(:UserFieldConfiguration, 'cf_missing')
        .and_raise(
          InstanceManagement::Exceptions::MissingDependencyException.new(
            'Missing Configuration', 'it:it', 'UserFieldConfiguration', 'cf_missing'
          )
        )

      expect do
        import([{
          'checklist_template_api_name' => 'tpl_a',
          'mapping_type' => 'dynamic',
          'conditions'   => { 'all' => [{ 'name' => 'cf_missing', 'operator' => 'is', 'value' => 'x' }] }
        }])
      end.to raise_error(InstanceManagement::Exceptions::MissingDependencyException)
    end
  end

  # ─────────────────────────────────────────────────────────────────────────
  # Mode coverage — the importer is mode-agnostic, so each context just hits
  # the happy path on the seeded MSP / ITSM account to catch any
  # mode-specific regression that creeps in via Account.current / Workspace.
  # ─────────────────────────────────────────────────────────────────────────
  shared_examples 'imports a single static mapping end-to-end' do
    it 'posts one create row for a resolvable template' do
      with_template('tpl_a', 'CLT-1')
      import([{ 'checklist_template_api_name' => 'tpl_a', 'mapping_type' => 'static', 'position' => 1 }])
      expect(posted[:count]).to eq(1)
      expect(posted_first).to include(
        'checklist_template_id' => 'CLT-1',
        'mapping_type' => 'static',
        'position' => 1
      )
    end
  end

  context 'ITSM mode' do
    include_examples 'imports a single static mapping end-to-end'
  end

  context 'MSP mode', account_mode: :msp do
    include_examples 'imports a single static mapping end-to-end'
  end
end
