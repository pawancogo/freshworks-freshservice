# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::BaseIntent, type: :unit do
  let(:test_class) do
    Class.new(described_class) do
      def expose
        {
          conversation_id: conversation_id,
          ext_channel_id: ext_channel_id,
          parent_thread_id: parent_thread_id,
          markdown_text: markdown_text,
          scope: scope,
          group_scope: group_scope?,
          dm_scope: dm_scope?
        }
      end
    end
  end

  let(:full_exposure_class) do
    Class.new(described_class) do
      def expose_annotations
        annotations
      end

      def expose_knowledge_flag
        knowledge_source_annotations
      end

      def expose_solution_article_ids
        solution_article_ids_from_annotations
      end

      def expose_article_id(annotation)
        solution_article_id_from_annotation(annotation)
      end

      def expose_sensitive
        sensitive_solution_articles?
      end

      def expose_private_article(article)
        private_article?(article)
      end

      def expose_solution_articles(ids)
        solution_articles(ids)
      end

      def expose_order_clause(ids)
        solution_articles_order_clause(ids)
      end

      def expose_first_message
        first_message
      end

      def expose_parse(body)
        parse_json_body(body)
      end

      def expose_action_annotations
        action_annotations
      end

      def expose_system_action_annotation
        system_action_annotation
      end

      def expose_system_action_id
        system_action_id
      end
    end
  end

  let(:base_params) do
    {
      product_ticket_id: 'ticket-from-root',
      metadata: {
        channel_context: {
          conversation_id: 'conv-ctx',
          ext_channel_id: 'ext-1',
          markdown_text: '**hello**',
          scope: 'GROUP',
          channel_thread_id: 't1',
          channel_message_id: 'm1'
        }
      },
      intent_params: {
        messages: [
          { message_content: { content: 'bot reply body' } }
        ]
      }
    }.with_indifferent_access
  end

  describe 'channel context helpers' do
    it 'returns nil metadata_channel_context when metadata omits channel_context' do
      mc_class = Class.new(described_class) do
        def expose_mc
          metadata_channel_context
        end
      end
      intent = mc_class.new(params: { metadata: {}, product_ticket_id: 't' }.with_indifferent_access)
      expect(intent.expose_mc).to be_nil
    end

    it 'defaults channel_context to metadata_channel_context' do
      cc_class = Class.new(described_class) do
        def expose_cc
          channel_context
        end

        def expose_mc
          metadata_channel_context
        end
      end
      intent = cc_class.new(params: base_params)
      expect(intent.expose_cc).to eq(intent.expose_mc)
    end

    it 'returns nil markdown_text when metadata channel_context is absent' do
      intent = test_class.new(params: { metadata: {}, product_ticket_id: 't' }.with_indifferent_access)
      expect(intent.expose[:markdown_text]).to be_nil
    end

    it 'returns markdown_text from metadata channel_context' do
      intent = test_class.new(params: base_params)
      expect(intent.expose[:markdown_text]).to eq('**hello**')
    end

    it 'prefers conversation_id from channel_context over product_ticket_id when present' do
      intent = test_class.new(params: base_params)
      expect(intent.expose[:conversation_id]).to eq('conv-ctx')
    end

    it 'falls back to product_ticket_id when conversation_id is blank' do
      params = base_params.deep_dup
      params[:metadata][:channel_context].delete(:conversation_id)
      intent = test_class.new(params: params)
      expect(intent.expose[:conversation_id]).to eq('ticket-from-root')
    end

    it 'resolves ext_channel_id from external_group_id when ext_channel_id is blank' do
      params = base_params.deep_dup
      params[:metadata][:channel_context].delete(:ext_channel_id)
      params[:metadata][:channel_context][:external_group_id] = 'group-ext'
      intent = test_class.new(params: params)
      expect(intent.expose[:ext_channel_id]).to eq('group-ext')
    end

    it 'resolves parent_thread_id in channel_thread_id, channel_message_id, dm_thread_id order' do
      intent = test_class.new(params: base_params)
      expect(intent.expose[:parent_thread_id]).to eq('t1')
    end

    it 'falls back parent_thread_id to channel_message_id then dm_thread_id' do
      params = base_params.deep_dup
      params[:metadata][:channel_context].delete(:channel_thread_id)
      params[:metadata][:channel_context][:dm_thread_id] = 'dm-9'
      intent = test_class.new(params: params)
      expect(intent.expose[:parent_thread_id]).to eq('m1')

      params[:metadata][:channel_context].delete(:channel_message_id)
      intent = test_class.new(params: params)
      expect(intent.expose[:parent_thread_id]).to eq('dm-9')
    end

    it 'derives scope and group/dm flags from metadata' do
      intent = test_class.new(params: base_params)
      expect(intent.expose[:scope]).to eq('GROUP')
      expect(intent.expose[:group_scope]).to be true
      expect(intent.expose[:dm_scope]).to be false
    end
  end

  describe '#message' do
    it 'returns A3 message_content text, distinct from markdown_text' do
      intent = test_class.new(params: base_params)
      expect(intent.send(:message)).to eq('bot reply body')
    end

    it 'strips HTML from message_content' do
      params = base_params.deep_dup
      params[:intent_params][:messages][0][:message_content][:content] =
        '<p>Hello<br>Would you like more info?</p>'
      intent = test_class.new(params: params)
      expect(intent.send(:message)).not_to include('<')
      expect(intent.send(:message)).to include('Hello')
      expect(intent.send(:message)).to include('Would you like more info?')
    end

    it 'strips HTML including nested emphasis tags' do
      params = base_params.deep_dup
      params[:intent_params][:messages][0][:message_content][:content] = '<p>Teams <strong>bold</strong></p>'
      intent = test_class.new(params: params)
      expect(intent.send(:message)).not_to include('<')
      expect(intent.send(:message)).to include('bold')
    end
  end

  describe '#catalog_item_id' do
    it 'returns catalog_id from the first action annotation request.body JSON string (Agent Studio)' do
      params = base_params.deep_dup
      params[:intent_params][:messages][0][:annotations] = [
        {
          type: 'action',
          request: { body: '{"catalog_id":176580}' }
        }
      ]
      intent = test_class.new(params: params)
      expect(intent.send(:catalog_item_id)).to eq(176_580)
    end

    it 'returns catalog_id when request.body is already a Hash' do
      params = base_params.deep_dup
      params[:intent_params][:messages][0][:annotations] = [
        {
          type: 'action',
          request: { body: { catalog_id: 42 } }
        }
      ]
      intent = test_class.new(params: params)
      expect(intent.send(:catalog_item_id)).to eq(42)
    end

    it 'returns nil when no action annotation exists' do
      params = base_params.deep_dup
      params[:intent_params][:messages][0][:annotations] = [
        { type: 'other', data: {} }
      ]
      intent = test_class.new(params: params)
      expect(intent.send(:catalog_item_id)).to be_nil
    end

    it 'returns nil when request.body omits catalog_id' do
      params = base_params.deep_dup
      params[:intent_params][:messages][0][:annotations] = [
        { type: 'action', request: { body: '{}' } }
      ]
      intent = test_class.new(params: params)
      expect(intent.send(:catalog_item_id)).to be_nil
    end

    it 'returns nil when request.body JSON is invalid' do
      params = base_params.deep_dup
      params[:intent_params][:messages][0][:annotations] = [
        { type: 'action', request: { body: 'not-json{' } }
      ]
      intent = test_class.new(params: params)
      expect(intent.send(:catalog_item_id)).to be_nil
    end
  end

  describe '#call' do
    it 'raises NotImplementedError with a message naming the concrete class' do
      expect { described_class.new(params: base_params).call }
        .to raise_error(NotImplementedError, /must implement #call/)
    end
  end

  describe 'parent_thread_id edge cases (dm_thread_id branch)' do
    it 'returns dm_thread_id when channel_thread_id and channel_message_id are absent' do
      params = base_params.deep_dup
      ctx = params[:metadata][:channel_context]
      ctx.delete(:channel_thread_id)
      ctx.delete(:channel_message_id)
      ctx[:dm_thread_id] = 'dm-only'
      intent = test_class.new(params: params)
      expect(intent.expose[:parent_thread_id]).to eq('dm-only')
    end
  end

  describe '#annotations and knowledge-source helpers' do
    let(:solution_article_type) { described_class::KNOWLEDGE_SOURCE_ANNOTATION_TYPE_STRINGS[:solution_article] }

    def params_with_message(msg)
      {
        intent_params: { messages: [msg] },
        metadata: { channel_context: {} }
      }.with_indifferent_access
    end

    it 'returns empty array when first message has no annotations key (|| [])' do
      intent = full_exposure_class.new(params: params_with_message(message_content: { content: 'x' }))
      expect(intent.expose_annotations).to eq([])
    end

    it 'is false for knowledge_source_annotations when types do not match' do
      intent = full_exposure_class.new(
        params: params_with_message(
          message_content: { content: 'x' },
          annotations: [{ type: 'other', data: {} }]
        )
      )
      expect(intent.expose_knowledge_flag).to be false
    end

    it 'is true for knowledge_source_annotations when a known type is present' do
      intent = full_exposure_class.new(
        params: params_with_message(
          message_content: { content: 'x' },
          annotations: [{ type: solution_article_type, data: { id: 1 } }]
        )
      )
      expect(intent.expose_knowledge_flag).to be true
    end

    it 'collects solution article ids from annotations (select + filter_map)' do
      intent = full_exposure_class.new(
        params: params_with_message(
          message_content: { content: 'x' },
          annotations: [
            { type: 'noise', data: {} },
            { type: solution_article_type, data: { id: 10 } },
            { type: solution_article_type, data: { id: nil }, id_at_source: '22' }
          ]
        )
      )
      expect(intent.expose_solution_article_ids).to eq([10, '22'])
    end

    it 'reads solution_article_id_from_annotation from data[:id]' do
      intent = full_exposure_class.new(params: params_with_message(message_content: { content: 'x' }))
      ann = { type: solution_article_type, data: { id: 7 } }
      expect(intent.expose_article_id(ann)).to eq(7)
    end

    it 'reads solution_article_id_from_annotation from data[:article_id] when id missing' do
      intent = full_exposure_class.new(params: params_with_message(message_content: { content: 'x' }))
      ann = { type: solution_article_type, data: { article_id: 8 } }
      expect(intent.expose_article_id(ann)).to eq(8)
    end

    it 'reads solution_article_id_from_annotation from id_at_source when data ids absent' do
      intent = full_exposure_class.new(params: params_with_message(message_content: { content: 'x' }))
      ann = { type: solution_article_type, data: {}, id_at_source: 99 }
      expect(intent.expose_article_id(ann)).to eq(99)
    end
  end

  describe '#action_annotations / #system_action_annotation / #system_action_id' do
    def params_with_action_annotations(action_annotations)
      {
        intent_params: {
          messages: [
            {
              message_content: { content: 'x' },
              action_annotations: action_annotations
            }
          ]
        },
        metadata: { channel_context: {} }
      }.with_indifferent_access
    end

    it 'returns [] when first message has no action_annotations' do
      params = {
        intent_params: { messages: [{ message_content: { content: 'x' } }] },
        metadata: { channel_context: {} }
      }.with_indifferent_access
      intent = full_exposure_class.new(params: params)

      expect(intent.expose_action_annotations).to eq([])
    end

    it 'returns first action annotation with system_action_info and exposes its id' do
      action_ann = [
        { meta: { other: { id: 'x' } } },
        { meta: { system_action_info: { id: 'show_my_tickets' } } }
      ]
      intent = full_exposure_class.new(params: params_with_action_annotations(action_ann))

      expect(intent.expose_system_action_annotation).to eq(action_ann.second.with_indifferent_access)
      expect(intent.expose_system_action_id).to eq('show_my_tickets')
    end

    it 'returns nil system_action_id when no system action annotation exists' do
      intent = full_exposure_class.new(
        params: params_with_action_annotations([{ meta: { foo: 'bar' } }])
      )

      expect(intent.expose_system_action_annotation).to be_nil
      expect(intent.expose_system_action_id).to be_nil
    end
  end

  describe '#sensitive_solution_articles?, #private_article?, #solution_articles' do
    let(:user) { instance_double(User, id: 101) }
    let(:account) { instance_double(Account) }
    let(:relation) { double('solution_articles_relation') }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(User).to receive(:current).and_return(user)
    end

    def sensitive_params(annotations)
      {
        intent_params: { messages: [{ message_content: { content: 'x' }, annotations: annotations }] },
        metadata: { channel_context: {} }
      }.with_indifferent_access
    end

    it 'returns false when solution_article_ids_from_annotations is blank' do
      intent = full_exposure_class.new(
        params: sensitive_params(
          [{ type: described_class::KNOWLEDGE_SOURCE_ANNOTATION_TYPE_STRINGS[:solution_article], data: {} }]
        )
      )
      expect(intent.expose_sensitive).to be false
    end

    it 'returns true when any loaded article is external' do
      article = double('SolutionArticle', external?: true)
      sa_type = described_class::KNOWLEDGE_SOURCE_ANNOTATION_TYPE_STRINGS[:solution_article]
      intent = full_exposure_class.new(
        params: sensitive_params([{ type: sa_type, data: { id: 5 } }])
      )

      allow(account).to receive(:solution_articles).and_return(relation)
      allow(relation).to receive(:exclude_archived_ws).and_return(relation)
      allow(relation).to receive(:order).and_return(relation)
      allow(relation).to receive(:visible_to).with(user).and_return(relation)
      allow(relation).to receive(:where).with(id: [5]).and_return([article])

      expect(intent.expose_sensitive).to be true
    end

    it 'returns true when any loaded article is private (folder visibility > 2)' do
      folder = double('Folder', visibility: 3)
      article = double('SolutionArticle', external?: false, folder: folder)
      sa_type = described_class::KNOWLEDGE_SOURCE_ANNOTATION_TYPE_STRINGS[:solution_article]
      intent = full_exposure_class.new(
        params: sensitive_params([{ type: sa_type, data: { id: 6 } }])
      )

      allow(account).to receive(:solution_articles).and_return(relation)
      allow(relation).to receive(:exclude_archived_ws).and_return(relation)
      allow(relation).to receive(:order).and_return(relation)
      allow(relation).to receive(:visible_to).with(user).and_return(relation)
      allow(relation).to receive(:where).with(id: [6]).and_return([article])

      expect(intent.expose_sensitive).to be true
    end

    it 'delegates private_article? to folder visibility' do
      folder = double('Folder', visibility: 1)
      article = double('SolutionArticle', folder: folder)
      intent = full_exposure_class.new(params: { metadata: { channel_context: {} } })
      expect(intent.expose_private_article(article)).to be false

      allow(folder).to receive(:visibility).and_return(3)
      expect(intent.expose_private_article(article)).to be true
    end

    it 'treats nil folder as non-private' do
      article = double('SolutionArticle', folder: nil)
      intent = full_exposure_class.new(params: { metadata: { channel_context: {} } })
      expect(intent.expose_private_article(article)).to be false
    end

    it 'builds the solution_articles query chain with field order' do
      intent = full_exposure_class.new(params: { metadata: { channel_context: {} } })
      ids = [3, 1, 2]
      allow(account).to receive(:solution_articles).and_return(relation)
      allow(relation).to receive(:exclude_archived_ws).and_return(relation)
      expect(relation).to receive(:order) do |clause|
        expect(clause).to be_a(Arel::Nodes::SqlLiteral)
        expect(clause.to_s).to include('field(solution_articles.id')
        relation
      end
      allow(relation).to receive(:visible_to).with(user).and_return(relation)
      allow(relation).to receive(:where).with(id: ids).and_return(relation)

      expect(intent.expose_solution_articles(ids)).to eq(relation)
    end
  end

  describe '#first_message' do
    it 'memoizes the first message hash' do
      params = base_params.deep_dup
      intent = full_exposure_class.new(params: params)
      m1 = intent.expose_first_message
      m2 = intent.expose_first_message
      expect(m1.object_id).to eq(m2.object_id)
    end

    it 'returns {} when intent_params.messages is empty' do
      intent = full_exposure_class.new(
        params: { intent_params: { messages: [] }, metadata: { channel_context: {} } }.with_indifferent_access
      )
      expect(intent.expose_first_message).to eq({})
    end

    it 'returns {} when intent_params is missing' do
      intent = full_exposure_class.new(params: { metadata: { channel_context: {} } }.with_indifferent_access)
      expect(intent.expose_first_message).to eq({})
    end
  end

  describe '#form_completion_type and #catalog_item_from_service_item_data' do
    let(:service_item_class) do
      Class.new(described_class) do
        def expose_form_completion_type
          form_completion_type
        end

        def expose_catalog_item
          catalog_item_from_service_item_data
        end
      end
    end

    let(:user) { instance_double(User) }
    let(:catalog_items) { instance_double('CatalogItemsRelation') }
    let(:account) { instance_double(Account, catalog_items: catalog_items) }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(User).to receive(:current).and_return(user)
    end

    it 'returns form_completion_type from service_item_data' do
      params = base_params.deep_dup
      params[:intent_params][:messages][0][:service_item_data] = { form_completion_type: 'PARTIAL' }
      intent = service_item_class.new(params: params)
      expect(intent.expose_form_completion_type).to eq('PARTIAL')
    end

    it 'returns empty string when service_item_data omits form_completion_type' do
      params = base_params.deep_dup
      params[:intent_params][:messages][0][:service_item_data] = { catalog_id: 1 }
      intent = service_item_class.new(params: params)
      expect(intent.expose_form_completion_type).to eq('')
    end

    it 'returns empty string for form_completion_type when service_item_data is absent' do
      params = base_params.deep_dup
      intent = service_item_class.new(params: params)
      expect(intent.expose_form_completion_type).to eq('')
    end

    it 'returns nil from catalog_item_from_service_item_data when catalog_id is blank' do
      params = base_params.deep_dup
      params[:intent_params][:messages][0][:service_item_data] = { catalog_id: nil }
      intent = service_item_class.new(params: params)
      expect(intent.expose_catalog_item).to be_nil
    end

    it 'returns nil from catalog_item_from_service_item_data when catalog_id is empty string' do
      params = base_params.deep_dup
      params[:intent_params][:messages][0][:service_item_data] = { catalog_id: '' }
      intent = service_item_class.new(params: params)
      expect(intent.expose_catalog_item).to be_nil
    end

    it 'loads catalog item by id when catalog_id is present' do
      item = instance_double('CatalogItem')
      params = base_params.deep_dup
      params[:intent_params][:messages][0][:service_item_data] = { catalog_id: '99' }
      expect(catalog_items).to receive(:find_by).with(id: '99').once.and_return(item)
      intent = service_item_class.new(params: params)
      expect(intent.expose_catalog_item).to eq(item)
      # memoized second call does not hit find_by again
      expect(intent.expose_catalog_item).to eq(item)
    end

    it 'assigns catalog_id from string-keyed service_item_data (line 116 with indifferent dig)' do
      item = instance_double('CatalogItem')
      params = base_params.deep_dup
      params[:intent_params][:messages][0][:service_item_data] = { 'catalog_id' => '77' }
      expect(catalog_items).to receive(:find_by).with(id: '77').once.and_return(item)
      intent = service_item_class.new(params: params)
      expect(intent.expose_catalog_item).to eq(item)
    end
  end

  describe '#parse_json_body' do
    let(:intent) { full_exposure_class.new(params: base_params) }

    it 'wraps a Hash with indifferent access' do
      result = intent.expose_parse({ status: 'open' })
      expect(result).to eq('status' => 'open')
      expect(result).to be_a(ActiveSupport::HashWithIndifferentAccess)
    end

    it 'returns non-String bodies as-is (non-Hash)' do
      expect(intent.expose_parse(nil)).to be_nil
      expect(intent.expose_parse(42)).to eq(42)
    end

    it 'parses a JSON string to HashWithIndifferentAccess' do
      result = intent.expose_parse('{"ok":true}')
      expect(result).to eq('ok' => true)
      expect(result).to be_a(ActiveSupport::HashWithIndifferentAccess)
    end

    it 'returns non-Hash parsed JSON as-is' do
      expect(intent.expose_parse('[1,3]')).to eq([1, 3])
    end

    it 'returns nil when JSON is invalid' do
      expect(intent.expose_parse('{bad')).to be_nil
    end
  end
end
