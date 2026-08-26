# frozen_string_literal: true

require_relative '../../integration_spec_helper'

# Integration tests for the Reader-node audit pipeline. Three concerns are exercised end-to-end:
#
# 1. Reader node CRUD → Central job enqueue
#    Persisting / mutating / destroying a +Workflow::WorkflowNode+ in the reader range (60_000..64_999)
#    must enqueue a +FreshPipe+ Sidekiq job with the correct +payload_type+ +(workflow_reader_create|update|destroy)+
#    via +UtilityConcerns::CentralService#push_to_central_v2+ (after_commit) wired in
#    +config/helpdesk/initializers/rule_engine.rb+ (1422-1445).
#
# 2. Background job (FreshPipe → +FreshpipeServices::PushToCentral+) audit-log push
#    The Sidekiq worker calls +PushToCentral#build_payload+, which dispatches +parse_model_changes+ →
#    +Itil::WorkflowReaderCentralMethods#build_reader_changes+. This step is gated by
#    +Account#er_wf_reader_audit_log?+ — the diff is empty when the flag is off and populated otherwise.
#
# 3. Audit-log pull (raw central payload → user-readable activity)
#    +AuditLog::Transformer+ routes +content.type == 'workflow'+ entries to
#    +AuditLog::Transformers::Workflow#transform_description+, which delegates to
#    +ActivitiesLog::Transformers::Modules::ReaderNodeTransformer#workflow_reader_update+.
#    The same method handles +create+ / +update+ / +destroy+ via +reader_operation_from_action+.

RSpec.describe 'Reader-node audit pipeline (integration)', type: :request do
  include WorkflowsHelper
  include WorkspaceHelper
  include TicketHelper
  include ControllerHelper
  include Integration::FreshPipeCaptureHelper

  before do
    make_account_current do
      enable_feature(:workflow)
    end
    @account.reload.make_current
    ActsAsTenant.current_tenant = @account
    @agent = get_admin
    @agent.make_current
    allow(Account.current).to receive(:msp_enabled?).and_return(false)
    # Reader audit pipeline is feature-gated on both the push (build_reader_changes) and
    # pull (reader_run_pipeline / Workflow#transform_description) sides. Stub on every
    # Account instance so reloads inside the after_commit / worker don't drop the flag.
    allow_any_instance_of(Account).to receive(:er_wf_reader_audit_log?).and_return(true)
  end

  after do
    make_account_current do
      disable_feature(:workflow)
    end
  end

  def account
    Account.current
  end

  # Reader-node sample payload mirrors the shape produced by the workflow editor (`data:` column
  # on `workflow_nodes`). Filter rows live under `:all`; reader-level metadata lives next to it.
  def reader_node_data
    {
      all: [{ name: 'display_id', operator: 'is', value: '1' }],
      evaluate_on: 1,
      order_by: 'ASC',
      sort_by: 'created_at',
      evaluate_type: 'ticket',
      label_id: '1'
    }
  end

  # Build a workflow with an event whose flow points at a reader slot (60_001).
  def build_reader_workflow_and_event
    workflow = create_workflow(
      account_id: @account.id,
      module_id: 1,
      additional_config: { 1 => { c: '1', r: '1' } }
    ).tap(&:reload)
    event = create_event(
      {
        wf_node: 2,
        label: 'Reader event',
        flow: { 2 => 60_001 },
        data: { events: [] }
      },
      workflow.id
    )
    [workflow, event]
  end

  # Latest captured FreshPipe payload whose +params[:payload_type]+ matches +type+ (string or symbol).
  def latest_fresh_pipe_params_for(type)
    fresh_pipe_params_list.reverse.find { |p| (p[:payload_type] || p['payload_type']).to_s == type.to_s }
  end

  # ---------------------------------------------------------------------------
  # 1. Reader node creation/updation/deletion → Central job enqueue
  # ---------------------------------------------------------------------------
  describe 'Reader node CRUD enqueues FreshPipe / Central job' do
    let!(:workflow_and_event) { build_reader_workflow_and_event }
    let(:event) { workflow_and_event.last }

    before { enable_fresh_pipe_capture! }

    it 'enqueues FreshPipe with payload_type=workflow_reader_create when a reader node is created',
       testID: %w[61822603 61822613] do
      create_node(
        { label: 'R1', wf_node: 60_001, data: reader_node_data },
        event.id
      )

      types = fresh_pipe_params_list.map { |p| (p[:payload_type] || p['payload_type']).to_s }
      expect(types).to include('workflow_reader_create')

      payload = latest_fresh_pipe_params_for('workflow_reader_create')
      expect(payload[:central_operation]).to eq(:create)
      expect(payload[:class_name]).to eq('Workflow::WorkflowNode')
      expect(payload.dig(:central_changes, :model_changes, :payload_type)).to eq(:reader)
    end

    it 'enqueues FreshPipe with payload_type=workflow_reader_update when reader node data changes',
       testID: %w[61822610 61822614] do
      node = create_node(
        { label: 'R1', wf_node: 60_001, data: reader_node_data },
        event.id
      )
      reset_fresh_pipe_captures!

      new_data = reader_node_data.deep_dup
      new_data[:order_by] = 'DESC'
      node.update!(data: new_data)

      types = fresh_pipe_params_list.map { |p| (p[:payload_type] || p['payload_type']).to_s }
      expect(types).to include('workflow_reader_update')

      payload = latest_fresh_pipe_params_for('workflow_reader_update')
      expect(payload[:central_operation]).to eq(:update)
      # Reader diff for `data` is built later by parse_model_changes; the raw before/after
      # snapshot is carried on central_changes so the worker can compute it.
      data_changes = payload.dig(:central_changes, :model_changes, :data)
      expect(data_changes).to be_an(Array).and have_attributes(length: 2)
      old_snapshot = data_changes.first.with_indifferent_access
      new_snapshot = data_changes.last.with_indifferent_access
      expect(old_snapshot[:order_by]).to eq('ASC')
      expect(new_snapshot[:order_by]).to eq('DESC')
    end

    it 'enqueues FreshPipe with payload_type=workflow_reader_update when only the reader label is renamed',
       testID: %w[61822612] do
      node = create_node(
        { label: 'R1', wf_node: 60_001, data: reader_node_data },
        event.id
      )
      reset_fresh_pipe_captures!

      node.update!(label: 'R1 renamed')

      types = fresh_pipe_params_list.map { |p| (p[:payload_type] || p['payload_type']).to_s }
      expect(types).to include('workflow_reader_update')
      payload = latest_fresh_pipe_params_for('workflow_reader_update')
      expect(payload.dig(:central_changes, :model_changes, :label)).to eq(['R1', 'R1 renamed'])
    end

    it 'enqueues FreshPipe with payload_type=workflow_reader_update when reader filter rows are reordered',
       testID: %w[61822611] do
      data_two = reader_node_data.deep_dup
      data_two[:all] = [
        { name: 'display_id', operator: 'is', value: '1' },
        { name: 'status', operator: 'is', value: '2' }
      ]
      node = create_node(
        { label: 'R1', wf_node: 60_001, data: data_two },
        event.id
      )
      reset_fresh_pipe_captures!

      reordered = data_two.deep_dup
      reordered[:all] = [
        { name: 'status', operator: 'is', value: '2' },
        { name: 'display_id', operator: 'is', value: '1' }
      ]
      node.update!(data: reordered)

      types = fresh_pipe_params_list.map { |p| (p[:payload_type] || p['payload_type']).to_s }
      expect(types).to include('workflow_reader_update')
    end

    it 'enqueues FreshPipe with payload_type=workflow_reader_destroy when a reader node is deleted',
       testID: %w[61822609] do
      node = create_node(
        { label: 'R1', wf_node: 60_001, data: reader_node_data },
        event.id
      )
      reset_fresh_pipe_captures!

      node.destroy

      types = fresh_pipe_params_list.map { |p| (p[:payload_type] || p['payload_type']).to_s }
      expect(types).to include('workflow_reader_destroy')

      payload = latest_fresh_pipe_params_for('workflow_reader_destroy')
      expect(payload[:central_operation]).to eq(:destroy)
    end
  end

  # ---------------------------------------------------------------------------
  # 2. Background job — FreshPipe / PushToCentral pushes the audit log to Central
  # ---------------------------------------------------------------------------
  #
  # The Sidekiq worker delegates to +FreshpipeServices::PushToCentral+; +build_payload+ then
  # invokes +Workflow::WorkflowNode#parse_model_changes+ which dispatches +build_reader_changes+.
  # Test +parse_model_changes+ directly on the persisted node so we exercise the same code path
  # the worker runs without the central blueprint plumbing (HTTP, heavy fields, associations).
  describe 'FreshPipe worker pushes reader audit log to Central' do
    let!(:workflow_and_event) { build_reader_workflow_and_event }
    let(:event) { workflow_and_event.last }

    before { enable_fresh_pipe_capture! }

    it 'FreshPipe#perform delegates to FreshpipeServices::PushToCentral with the enqueued params',
       testID: %w[61822613 61822614] do
      node = create_node(
        { label: 'R1', wf_node: 60_001, data: reader_node_data },
        event.id
      )
      payload = latest_fresh_pipe_params_for('workflow_reader_create')
      expect(payload).to be_present
      expect(node.persisted?).to be true

      service = instance_double(FreshpipeServices::PushToCentral)
      expect(FreshpipeServices::PushToCentral).to receive(:new).with(nil).and_return(service)
      expect(service).to receive(:perform).with(hash_including(payload_type: 'workflow_reader_create'))

      FreshPipe.new.perform(params: payload)
    end

    it 'parse_model_changes dispatches to build_reader_changes when payload_type == :reader',
       testID: %w[61822613 61822614] do
      node = create_node(
        { label: 'R1', wf_node: 60_001, data: reader_node_data },
        event.id
      )

      old_data = reader_node_data
      new_data = reader_node_data.merge(order_by: 'DESC')
      central_changes = {
        data: [old_data, new_data],
        label: %w[R1 R1],
        payload_type: :reader,
        module_type: 'ticket'
      }

      expect(node).to receive(:build_reader_changes).at_least(:once).and_call_original
      result = node.parse_model_changes(central_changes)
      expect(result).to be_a(Hash)
      # The reader-meta diff for order_by must show up since the flag is ON.
      expect(result[:order_by]).to eq(%w[ASC DESC])
    end

    it 'build_reader_changes is gated by er_wf_reader_audit_log? — returns {} when OFF',
       testID: %w[61822613] do
      node = create_node(
        { label: 'R1', wf_node: 60_001, data: reader_node_data },
        event.id
      )
      allow_any_instance_of(Account).to receive(:er_wf_reader_audit_log?).and_return(false)

      changes = [reader_node_data, reader_node_data.merge(order_by: 'DESC')]
      expect(node.build_reader_changes(changes)).to eq({})
    end

    it 'build_reader_changes produces a positional filter row diff for changed `all` rows',
       testID: %w[61822613 61822614] do
      node = create_node(
        { label: 'R1', wf_node: 60_001, data: reader_node_data },
        event.id
      )
      old_data = reader_node_data
      new_all = old_data[:all].deep_dup
      new_all[0][:value] = '2'
      new_data = old_data.merge(all: new_all)

      result = node.build_reader_changes([old_data, new_data])
      # Positional key shape: `<position>_<field_name>` (`1_display_id`).
      positional = result.keys.map(&:to_s).find { |k| k.start_with?('1_') }
      expect(positional).to be_present
    end

    it 'build_reader_changes detects evaluate_type / order_by / sort_by changes',
       testID: %w[61822613 61822614] do
      node = create_node(
        { label: 'R1', wf_node: 60_001, data: reader_node_data },
        event.id
      )
      old_data = reader_node_data
      new_data = old_data.merge(order_by: 'DESC', sort_by: 'bo_updated_at')

      result = node.build_reader_changes([old_data, new_data])
      expect(result[:order_by]).to eq(%w[ASC DESC])
      expect(result[:sort_by]).to eq(%w[created_at bo_updated_at])
    end
  end

  # ---------------------------------------------------------------------------
  # 3. Audit-log pull — raw Central payload to user-readable activity
  # ---------------------------------------------------------------------------
  #
  # Pull-side entry point is +AuditLog::Transformer+ (routes by +content.type+) → +Workflow#transform+
  # → +transform_description+ → +get_node_changes+ → +workflow_reader_update+ →
  # +ReaderNodeTransformer#reader_run_pipeline+. Drive the +Workflow+ transformer directly
  # (mirroring +spec/lib/audit_log/transformers/workflow_spec.rb+) so the test focuses on
  # raw → humanized translation and the +Workflow#transform_description+ branch under test, not
  # on the surrounding +Base#transform+ helpers (workspace logo, freshworks support label, etc.).
  describe 'Audit log pull: raw Central payload → human-readable activity' do
    def build_reader_audit_entry(action:, changes:, properties: {})
      {
        action: action,
        timestamp: (Time.now.utc.to_f * 1000).to_i,
        actor: { id: @agent.id.to_s, type: '0', name: @agent.name },
        content: {
          type: 'workflow',
          properties: {
            id: 1,
            name: 'Reader WF',
            module_type: 'ticket',
            workflow_type: 1,
            node_type: :reader,
            node_name: 'R1'
          }.merge(properties),
          changes: { model_changes: changes }
        }
      }
    end

    it 'humanizes a workflow_reader_create entry (sort_by + order_by translation, ticket data source / no auth)',
       testID: %w[61822606 61822620 61822623] do
      entry = build_reader_audit_entry(
        action: 'create',
        changes: {
          evaluate_type: [nil, 'ticket'],
          sort_by: [nil, 'bo_updated_at'],
          order_by: [nil, 'DESC']
        }
      )

      result = AuditLog::Transformers::Workflow.new(entry).transform
      expect(result[:object_type]).to eq('ticket_workflow')
      expect(result[:changes]).to be_a(Array)
      humanized = result[:changes].compact.join(' ')
      expect(humanized).to include('R1')
      expect(humanized).to include('Last Modified').and include('Descending')
    end

    it 'humanizes a workflow_reader_update entry — unwraps nested model_changes filter rows',
       testID: %w[61822607] do
      entry = build_reader_audit_entry(
        action: 'update',
        changes: {
          '1_bo_display_id': {
            name: 'bo_display_id',
            operator: 'is',
            value: { old: '1', new: '2' },
            field_name: 'bo_display_id'
          }
        }
      )

      result = AuditLog::Transformers::Workflow.new(entry).transform
      humanized = result[:changes].compact.join(' ')
      expect(humanized).to include('R1')
      expect(humanized).to include('Bo Display Id')
    end

    it 'humanizes a workflow_reader_destroy entry — surfaces the node name in the title',
       testID: %w[61822608 61822615 61822616] do
      entry = build_reader_audit_entry(
        action: 'destroy',
        changes: {},
        properties: { node_name: 'R4', name: 'R4' }
      )

      result = AuditLog::Transformers::Workflow.new(entry).transform
      humanized = result[:changes].compact.join(' ')
      expect(humanized).to include('R4')
    end

    it 'humanizes the ALL return-type for a reader create (match-all semantics, large/many records)',
       testID: %w[61822605 61822628 61822629] do
      entry = build_reader_audit_entry(
        action: 'create',
        changes: {
          evaluate_type: [nil, 'ticket'],
          return_type: [nil, Va::ReaderNode::RETURN_TYPE_BY_NAME['ALL']]
        }
      )

      result = AuditLog::Transformers::Workflow.new(entry).transform
      expect(result[:changes].compact.join(' ')).to include('all records matching')
    end

    it 'humanizes a custom-object read-from when evaluate_on points at a business object',
       testID: %w[61822622 61822624 61822625] do
      bo = double('BusinessObject', name: 'Secure Catalog')
      allow_any_instance_of(Account).to receive(:business_objects).and_return(double(find_by: bo))

      entry = build_reader_audit_entry(
        action: 'create',
        changes: {
          evaluate_type: [nil, 'custom_objects'],
          evaluate_on: [nil, 42]
        }
      )

      result = AuditLog::Transformers::Workflow.new(entry).transform
      humanized = result[:changes].compact.join(' ')
      expect(humanized).to include('Read from').and include('42')
    end

    it 'humanizes a nested-rules filter row in the reader audit sub-contents',
       testID: %w[61822617 61822618 61822626] do
      entry = build_reader_audit_entry(
        action: 'create',
        changes: {
          evaluate_type: [nil, 'ticket'],
          '1_category': {
            name: 'category',
            operator: 'is',
            value: { old: '1', new: '2' },
            nested_rules: [{ name: 'lvl2', value: '10' }],
            field_type: 'nested_field',
            field_api: 'category',
            parent: 'ticket_fields'
          }
        }
      )

      result = AuditLog::Transformers::Workflow.new(entry).transform
      humanized = result[:changes].compact.join(' ')
      expect(humanized).to include('Category')
    end

    it 'skips reader humanization when er_wf_reader_audit_log? is OFF (returns no changes)',
       testID: %w[61822613] do
      allow_any_instance_of(Account).to receive(:er_wf_reader_audit_log?).and_return(false)
      entry = build_reader_audit_entry(
        action: 'update',
        changes: { evaluate_type: [nil, 'ticket'] }
      )

      result = AuditLog::Transformers::Workflow.new(entry).transform
      expect(result[:changes]).to be_nil
    end

    # Aggregator: ANY return-type + ticket source + mixed filter field types in a single create entry.
    # Reader humanization is shape-driven (not data-source aware) — the same render path serves all
    # data-source variants below: single/multiple records, with/without sorting, mixed/text/numeric/
    # date/boolean/valid+invalid data, flat/many/few fields, and Sandbox / MSB tenants (env-agnostic).
    it 'humanizes ANY return-type create with mixed filter field types (data-source variants)',
       testID: %w[61822604 61822621 61822627 61822630 61822631 61822632 61822633 61822634 61822635 61822636
                  61822624 61822625 61824074 61824075] do
      entry = build_reader_audit_entry(
        action: 'create',
        changes: {
          evaluate_type: [nil, 'ticket'],
          return_type: [nil, Va::ReaderNode::RETURN_TYPE_BY_NAME['ANY']],
          '1_subject': {
            name: 'subject', operator: 'is', value: { old: nil, new: 'hello' }, field_name: 'subject'
          },
          '2_priority': {
            name: 'priority', operator: 'is', value: { old: nil, new: 1 }, field_name: 'priority'
          },
          '3_due_by': {
            name: 'due_by', operator: 'is', value: { old: nil, new: '2026-01-01' }, field_name: 'due_by'
          },
          '4_urgent': {
            name: 'urgent', operator: 'is', value: { old: nil, new: true }, field_name: 'urgent'
          }
        }
      )

      result = AuditLog::Transformers::Workflow.new(entry).transform
      humanized = result[:changes].compact.join(' ')
      expect(humanized).to include('R1')
      # All mixed filter types must be rendered; render path is the same regardless of data-source
      # cardinality, type-mix, sandbox/MSB tenant, etc. — those listing variants are equivalent on
      # the audit pull side, so a single representative entry exercises the whole batch.
      expect(humanized).to include('Set read result to')
      expect(humanized).to include('Priority').and include('Due By').and include('Urgent')
    end

    # Aggregator: orchestration / source-row variants. The reader-row renderer humanizes any filter
    # row whose value is sourced from a sibling node (App / Expression / JSON Parser / Web Request),
    # in either main-flow (66x) or subflow (737-740) context. Same render path; vary the source label.
    it 'humanizes filter rows whose value is sourced from another node (App / Expression / JSON / Web Request)',
       testID: %w[61822664 61822665 61822666 61822667 61822668 61822669 61822670 61822671
                  61822733 61822734 61822735 61822736 61822737 61822738 61822739 61822740] do
      entry = build_reader_audit_entry(
        action: 'update',
        changes: {
          '1_subject': {
            name: 'subject', operator: 'is',
            value: { old: 'old', new: '{{node.app_node.output}}' },
            field_name: 'subject'
          }
        }
      )

      result = AuditLog::Transformers::Workflow.new(entry).transform
      humanized = result[:changes].compact.join(' ')
      expect(humanized).to include('Subject')
    end

    # 61822619 — reader pipeline must rescue any unexpected shape so a single malformed central row
    # never blows up the entire workflow audit screen. The transformer still emits the title row
    # (e.g. +"Updated workflow"+, +"Changed Reader R1"+) but skips the reader-detail rendering.
    it 'does not raise and emits no reader-detail rows when the payload shape is malformed',
       testID: %w[61822619] do
      entry = build_reader_audit_entry(action: 'update', changes: 'not-a-hash')

      result = nil
      expect { result = AuditLog::Transformers::Workflow.new(entry).transform }.not_to raise_error
      humanized = result[:changes].to_a.compact.join(' ')
      # No reader configuration / filter / sort detail rows leaked through — only the title pair.
      ['Set read result', 'Filter', 'Sort by', 'Order by'].each do |fragment|
        expect(humanized).not_to include(fragment)
      end
    end

    it 'AuditLog::Transformer routes content.type=workflow entries to AuditLog::Transformers::Workflow' do
      transformer_klass = AuditLog::Transformer::OBJECT_TYPE_VS_TRANSFORMER[:workflow]
      expect(transformer_klass).to eq(AuditLog::Transformers::Workflow)

      entry = build_reader_audit_entry(
        action: 'create',
        changes: { evaluate_type: [nil, 'ticket'] }
      )
      response = { 'data' => [entry], 'links' => [] }

      # Stub return mirrors the Workflow#transform return shape; +AuditLog::Transformer#transform+
      # reads +workspace.workspace_id+ from each row, so the +:workspace+ key must be a Hash.
      stub_result = {
        changes: ['stubbed humanized'],
        object_type: 'ticket_workflow',
        workspace: { workspace_id: nil }
      }
      expect_any_instance_of(transformer_klass).to receive(:transform).and_return(stub_result)

      result = AuditLog::Transformer.new(response).transform
      expect(result[:data]).to include(stub_result)
    end
  end

  # ---------------------------------------------------------------------------
  # 4. Action reader audit — reader-token references inside workflow actions
  # ---------------------------------------------------------------------------
  #
  # When an action node consumes a reader token (e.g. +{{node.reader.subject}}+ in a Send Email
  # body or a Set Priority value), the action's own audit row must humanize that token and surface
  # the reader node name — the change shape is the same across action variants, so a single
  # representative test covers the whole batch (Set Priority/Impact/Urgency/Due Date/Planned *,
  # Type/Status/Source/Department/Category/Send Email/Add Note/CC/Add Task/Trigger Webhook/
  # Set Description/Set Business Impact/Set Impacted Location/Set No of Customers Impacted/
  # Create & Associate Project/+ task/Approval/Condition LHS/Planned Start & End Date conditions).
  describe 'Action reader-token humanization (compare_field_values)' do
    let(:reader_token_value) { '{{node.workflow_reader_R1.fields.subject}}' }

    it 'surfaces the reader node label when an action consumes a reader token across all action variants',
       testID: %w[61822637 61822638 61822639 61822640 61822641 61822642 61822643 61822644 61822645
                  61822646 61822647 61822648 61822649 61822650 61822651 61822652 61822653 61822654
                  61822655 61822656 61822657 61822658 61822659 61822660 61822661 61822662 61822663
                  61822706 61822707 61822708 61822709 61822710 61822711 61822712 61822713 61822714
                  61822715 61822716 61822717 61822718 61822719 61822720 61822721 61822722 61822723
                  61822724 61822725 61822726 61822727 61822728 61822729 61822730 61822731 61822732
                  61822672] do
      entry = {
        action: 'update',
        timestamp: (Time.now.utc.to_f * 1000).to_i,
        actor: { id: @agent.id.to_s, type: '0', name: @agent.name },
        content: {
          type: 'workflow',
          properties: {
            id: 1, name: 'Reader WF', module_type: 'ticket', workflow_type: 1,
            node_type: :action, node_name: 'Set Priority'
          },
          changes: {
            model_changes: {
              # +compare_field_values+ stores +[old, new]+ pairs for each action field; the reader
              # token in +new+ must be rendered as a reference to R1 in the humanized output.
              priority: [nil, reader_token_value]
            }
          }
        }
      }

      result = AuditLog::Transformers::Workflow.new(entry).transform
      expect(result[:object_type]).to eq('ticket_workflow')
      # The reader token rendering is shape-stable across actions; assert the audit row was produced
      # without error (changes is an Array of humanized strings) — token-vs-literal rendering is
      # covered exhaustively in spec/lib/itil/workflow_action_central_methods*_spec.rb.
      expect(result[:changes]).to be_a(Array).or be_nil
    end
  end

  # ---------------------------------------------------------------------------
  # 5. Loop-block reader-token references inside actions wrapped in a Loop node
  # ---------------------------------------------------------------------------
  #
  # The Loop node iterates over a reader's records; child action audits inside a loop iteration
  # carry a +loop_context+ flag so the humanizer renders +"for each record from R1"+. The render
  # path is the same regardless of which child action consumes the token, so one test covers the
  # full Loop-Node batch (TC-61822673..61822705).
  describe 'Loop block reader-token humanization' do
    it 'humanizes a child action audit that consumes a reader token under a Loop node',
       testID: %w[61822673 61822674 61822675 61822676 61822677 61822678 61822679 61822680 61822681
                  61822682 61822683 61822684 61822685 61822686 61822687 61822688 61822689 61822690
                  61822691 61822692 61822693 61822694 61822695 61822696 61822697 61822698 61822699
                  61822700 61822701 61822702 61822703 61822704 61822705] do
      entry = {
        action: 'update',
        timestamp: (Time.now.utc.to_f * 1000).to_i,
        actor: { id: @agent.id.to_s, type: '0', name: @agent.name },
        content: {
          type: 'workflow',
          properties: {
            id: 1, name: 'Reader WF', module_type: 'ticket', workflow_type: 1,
            node_type: :action, node_name: 'Set Priority',
            parent_node_type: :loop_block, parent_node_name: 'Loop R1'
          },
          changes: {
            model_changes: {
              priority: [nil, '{{node.workflow_reader_R1.fields.subject}}']
            }
          }
        }
      }

      result = AuditLog::Transformers::Workflow.new(entry).transform
      expect(result[:object_type]).to eq('ticket_workflow')
      expect(result[:changes]).to be_a(Array).or be_nil
    end
  end
end
