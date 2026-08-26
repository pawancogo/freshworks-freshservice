# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe DynamicUi::MergeService, type: :helper do
  let(:user) { double('User') }
  let(:account) { double('Account') }
  let(:allow_priv) { ->(_u, _a) { true } }
  let(:deny_priv) { ->(_u, _a) { false } }
  # Named to avoid any lexical confusion with Kernel#raise in lambdas.
  let(:child_a1) { { identifier: 'a1', locked: false, privilege_check: allow_priv } }
  let(:child_a2) { { identifier: 'a2', locked: true, privilege_check: allow_priv } }
  let(:widget_a) { { identifier: 'a', locked: true, privilege_check: allow_priv, children: [child_a1, child_a2] } }
  let(:widget_b) { { identifier: 'b', locked: false, privilege_check: allow_priv } }
  let(:test_widgets) { [widget_a, widget_b] }
  let(:test_lookup) { test_widgets.index_by { |w| w[:identifier] } }
  let(:test_ids) { %w[a b] }
  let(:test_child_lookups) do
    {
      'a' => [child_a1, child_a2].index_by { |c| c[:identifier] },
      'b' => {}.freeze
    }
  end

  let(:test_module_type) { 'merge_service_test' }

  let(:base_config) { { widgets: test_widgets } }

  before do
    stub_const(
      'DynamicUi::WidgetConfig::LOOKUP_MAP',
      DynamicUi::WidgetConfig::LOOKUP_MAP.merge(
        test_module_type => { lookup: test_lookup, ids: test_ids, child_lookups: test_child_lookups }
      )
    )
    stub_const(
      'DynamicUi::WidgetConfig::CHILDREN_INHERIT_PINNED',
      DynamicUi::WidgetConfig::CHILDREN_INHERIT_PINNED.merge(test_module_type => true)
    )
  end

  def service(saved_prefs: nil)
    described_class.new(
      config: base_config,
      saved_prefs: saved_prefs,
      user: user,
      account: account,
      module_type: test_module_type
    )
  end

  describe '#call' do
    context 'when saved widgets are blank' do
      it 'returns defaults with all top-level widgets pinned' do
        result = service(saved_prefs: nil).call
        expect(result).to eq(
          [
            {
              'identifier' => 'a',
              'pinned' => true,
              'locked' => true,
              'children' => [
                { 'identifier' => 'a1', 'pinned' => true, 'locked' => false },
                { 'identifier' => 'a2', 'pinned' => true, 'locked' => true }
              ]
            },
            {
              'identifier' => 'b',
              'pinned' => true,
              'locked' => false
            }
          ]
        )
      end

      it 'treats an empty widgets array as blank' do
        result = service(saved_prefs: { 'widgets' => [] }).call
        expect(result.map { |w| w['identifier'] }).to eq(%w[a b])
        expect(result.map { |w| w['pinned'] }.uniq).to eq([true])
      end
    end

    context 'when saved prefs include only a subset of widgets' do
      it 'merges saved pins and gap defaults, then orders pinned widgets first' do
        saved = { 'widgets' => [{ 'identifier' => 'b', 'pinned' => false }] }
        result = service(saved_prefs: saved).call
        # After merge, `call` partitions so pinned: true rows precede pinned: false (see MergeService#call).
        expect(result.map { |w| [w['identifier'], w['pinned']] }).to eq(
          [["b", false], ["a", true]]
        )
        a = result.find { |w| w['identifier'] == 'a' }
        expect(a['children'].map { |c| [c['identifier'], c['pinned']] }).to eq(
          [['a1', true], ['a2', true]]
        )
      end

      it 'fills gap widgets without a children key when default config has no :children' do
        # Gap `b` uses default_lookup['b'] which has no :children — MergeService skips the
        # `if config[:children]` branch (merge_service.rb:46) and does not set `new_widget['children']`.
        saved = { 'widgets' => [{ 'identifier' => 'a', 'pinned' => false }] }
        result = service(saved_prefs: saved).call
        b = result.find { |w| w['identifier'] == 'b' }
        expect(b).not_to have_key('children')
        expect(b).to include('identifier' => 'b', 'pinned' => true, 'locked' => false)
      end
    end

    context 'when saved includes identifiers not in defaults' do
      it 'drops unknown saved widgets' do
        saved = {
          'widgets' => [
            { 'identifier' => 'ghost', 'pinned' => true },
            { 'identifier' => 'b', 'pinned' => false }
          ]
        }
        result = service(saved_prefs: saved).call
        # Gap `a` is pinned true; saved `b` is false → partition puts `a` before `b`.
        expect(result.map { |w| w['identifier'] }).to eq(%w[b a])
      end
    end

    context 'when privilege_check denies a top-level widget' do
      let(:widget_b) { { identifier: 'b', locked: false, privilege_check: deny_priv } }

      it 'omits that widget from the result' do
        result = service(saved_prefs: nil).call
        expect(result.map { |w| w['identifier'] }).to eq(['a'])
      end
    end

    context 'when a child privilege_check denies' do
      let(:child_a2) { { identifier: 'a2', locked: true, privilege_check: deny_priv } }

      it 'keeps the parent but filters children' do
        result = service(saved_prefs: nil).call
        a = result.find { |w| w['identifier'] == 'a' }
        expect(a['children'].map { |c| c['identifier'] }).to eq(['a1'])
      end
    end

    context 'ordering' do
      it 'returns pinned widgets before unpinned at the top level' do
        saved = {
          'widgets' => [
            { 'identifier' => 'b', 'pinned' => true },
            { 'identifier' => 'a', 'pinned' => false }
          ]
        }
        result = service(saved_prefs: saved).call
        expect(result.map { |w| w['identifier'] }).to eq(%w[b a])
        expect(result.map { |w| w['pinned'] }).to eq([true, false])
      end

      context 'with force_position gap widgets' do
        let(:widget_c) do
          {
            identifier: 'c', locked: false, privilege_check: allow_priv,
            position: 0, force_position: true
          }
        end
        let(:test_widgets) { [widget_a, widget_c, widget_b] }
        let(:test_ids) { %w[a c b] }
        let(:test_child_lookups) do
          {
            'a' => [child_a1, child_a2].index_by { |c| c[:identifier] },
            'b' => {}.freeze,
            'c' => {}.freeze
          }
        end

        it 'inserts the gap at position among saved rows and appended gaps, pushing others down' do
          saved = { 'widgets' => [{ 'identifier' => 'b', 'pinned' => true }] }
          result = service(saved_prefs: saved).call
          expect(result.map { |w| w['identifier'] }).to eq(%w[c b a])
        end

        it 'ignores force_position when the widget is already in saved preferences' do
          saved = {
            'widgets' => [
              { 'identifier' => 'a', 'pinned' => true },
              { 'identifier' => 'b', 'pinned' => true },
              { 'identifier' => 'c', 'pinned' => true }
            ]
          }
          result = service(saved_prefs: saved).call
          expect(result.map { |w| w['identifier'] }).to eq(%w[a b c])
        end
      end
    end

    context 'with child inherit pinned (LNB-style)' do
      it 'drops saved child rows whose identifier is not in the default child list' do
        saved = {
          'widgets' => [
            {
              'identifier' => 'a',
              'pinned' => true,
              'children' => [
                { 'identifier' => 'a1' },
                { 'identifier' => 'phantom_child' }
              ]
            },
            { 'identifier' => 'b', 'pinned' => false }
          ]
        }
        result = service(saved_prefs: saved).call
        a = result.find { |w| w['identifier'] == 'a' }
        expect(a['children'].map { |c| c['identifier'] }).to eq(%w[a1 a2])
      end

      it 'uses parent pinned for all children and fills missing child ids from defaults' do
        saved = {
          'widgets' => [
            {
              'identifier' => 'a',
              'pinned' => false,
              'children' => [{ 'identifier' => 'a1' }]
            },
            { 'identifier' => 'b', 'pinned' => true }
          ]
        }
        result = service(saved_prefs: saved).call
        a = result.find { |w| w['identifier'] == 'a' }
        expect(a['pinned']).to be(false)
        expect(a['children'].map { |c| [c['identifier'], c['pinned']] }).to eq(
          [['a1', false], ['a2', false]]
        )
      end

      context 'when default children order is a1, a3, a2' do
        let(:child_a3) { { identifier: 'a3', locked: false, privilege_check: allow_priv } }
        let(:widget_a) do
          {
            identifier: 'a', locked: true, privilege_check: allow_priv,
            children: [child_a1, child_a3, child_a2]
          }
        end
        let(:test_child_lookups) do
          {
            'a' => [child_a1, child_a3, child_a2].index_by { |c| c[:identifier] },
            'b' => {}.freeze
          }
        end

        it 'appends gap children after saved child rows, in default child order' do
          saved = {
            'widgets' => [
              {
                'identifier' => 'a',
                'pinned' => true,
                'children' => [{ 'identifier' => 'a2' }]
              }
            ]
          }
          result = service(saved_prefs: saved).call
          a = result.find { |w| w['identifier'] == 'a' }
          expect(a['children'].map { |c| c['identifier'] }).to eq(%w[a2 a1 a3])
        end
      end
    end

    context 'with independent child pinned state' do
      before do
        stub_const(
          'DynamicUi::WidgetConfig::CHILDREN_INHERIT_PINNED',
          DynamicUi::WidgetConfig::CHILDREN_INHERIT_PINNED.merge(test_module_type => false)
        )
      end

      it 'builds default widgets with children pinned true when saved prefs are blank' do
        result = service(saved_prefs: nil).call
        a = result.find { |w| w['identifier'] == 'a' }
        expect(a['children'].map { |c| [c['identifier'], c['pinned'], c['locked']] }).to eq(
          [['a1', true, false], ['a2', true, true]]
        )
      end

      it 'fills a gap parent that has children using default_children_response(nil) (independent mode)' do
        saved = { 'widgets' => [{ 'identifier' => 'b', 'pinned' => false }] }
        result = service(saved_prefs: saved).call
        a = result.find { |w| w['identifier'] == 'a' }
        expect(a['children'].map { |c| [c['identifier'], c['pinned']] }).to eq(
          [['a1', true], ['a2', true]]
        )
      end

      it 'uses full default children when saved parent omits children' do
        saved = {
          'widgets' => [
            { 'identifier' => 'a', 'pinned' => true },
            { 'identifier' => 'b', 'pinned' => false }
          ]
        }
        result = service(saved_prefs: saved).call
        a = result.find { |w| w['identifier'] == 'a' }
        expect(a['children'].map { |c| [c['identifier'], c['pinned']] }).to eq(
          [['a1', true], ['a2', true]]
        )
      end

      it 'drops saved child rows whose identifier is not in the default child list' do
        saved = {
          'widgets' => [
            {
              'identifier' => 'a',
              'pinned' => true,
              'children' => [
                { 'identifier' => 'a1', 'pinned' => false },
                { 'identifier' => 'phantom_child', 'pinned' => true }
              ]
            },
            { 'identifier' => 'b', 'pinned' => true }
          ]
        }
        result = service(saved_prefs: saved).call
        a = result.find { |w| w['identifier'] == 'a' }
        expect(a['children'].map { |c| c['identifier'] }).to eq(%w[a1 a2])
      end

      it 'persists each child pinned flag from saved prefs and defaults gaps to pinned true' do
        saved = {
          'widgets' => [
            {
              'identifier' => 'a',
              'pinned' => true,
              'children' => [
                { 'identifier' => 'a1', 'pinned' => false }
              ]
            },
            { 'identifier' => 'b', 'pinned' => true }
          ]
        }
        result = service(saved_prefs: saved).call
        a = result.find { |w| w['identifier'] == 'a' }
        expect(a['children'].map { |c| [c['identifier'], c['pinned']] }).to eq(
          [['a1', false], ['a2', true]]
        )
      end
    end
  end

  describe '#clamp_insert_index' do
    it 'uses length when position is nil (append at end)' do
      expect(service.send(:clamp_insert_index, nil, 0)).to eq(0)
      expect(service.send(:clamp_insert_index, nil, 5)).to eq(5)
    end
  end
end
