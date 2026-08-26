# frozen_string_literal: true
describe Va::Handlers::NestedField do
  context "#test_nested_field_methods" do
    it "test invalid rule/condition operator" do
      condition = RuleEngine::Condition.new({ name: 'condition', operator: 'invalid_operator' })
      rule_hash = { name: 'dummy', parent_type: 'reader', is_enhanced_reader_field: 'true', operator: 'invalid_operator', evaluate_on: '60001' }
      test_instance = Va::Handlers::NestedField.new(condition, rule_hash)
      evaluate_on = Class.new
      def evaluate_on.respond_to?(condition)
        condition.present?
      end
      expect(test_instance.match_nested_rules(evaluate_on)).to eq(false)
    end
    it "test lego record empty case" do
      condition = RuleEngine::Condition.new({ name: 'condition', operator: 'invalid_operator' })
      rule_hash = { name: 'dummy', parent_type: 'reader', is_enhanced_reader_field: 'true', operator: 'invalid_operator', evaluate_on: '60001' }
      test_instance = Va::Handlers::NestedField.new(condition, rule_hash)
      response = test_instance.safe_send(:get_value_from_reader_data, {}, 'dummy')
      expect(response).to eq(nil)
    end
  end

  context 'get_value method coverage' do
    let(:condition) { RuleEngine::Condition.new({ name: 'condition', operator: 'eq' }) }
    let(:obj) { double('Object') }

    context 'with subflow parent_type' do
      let(:rule_hash) { { parent_type: 'subflow', evaluate_on: 'test_key' } }
      let(:test_instance) { Va::Handlers::NestedField.new(condition, rule_hash) }

      before do
        allow(test_instance).to receive(:rule_hash).and_return(rule_hash)
        allow(test_instance).to receive(:get_value_from_subflow_data).and_return('subflow_value')
      end

      it 'covers get_value with subflow parent_type' do
        result = test_instance.send(:get_value, obj, 'test_key')
        expect(test_instance).to have_received(:get_value_from_subflow_data).with(obj, 'test_key')
        expect(result).to eq('subflow_value')
      end
    end

    context 'with input parent_type' do
      let(:rule_hash) { { parent_type: 'input', evaluate_on: 'test_key' } }
      let(:test_instance) { Va::Handlers::NestedField.new(condition, rule_hash) }

      before do
        allow(test_instance).to receive(:rule_hash).and_return(rule_hash)
        allow(test_instance).to receive(:get_value_from_subflow_data).and_return('input_value')
      end

      it 'covers get_value with input parent_type' do
        result = test_instance.send(:get_value, obj, 'test_key')
        expect(test_instance).to have_received(:get_value_from_subflow_data).with(obj, 'test_key')
        expect(result).to eq('input_value')
      end
    end

    context 'with reader parent_type and enhanced reader field' do
      let(:rule_hash) { { parent_type: 'reader', is_enhanced_reader_field: 'true', evaluate_on: 'test_key' } }
      let(:test_instance) { Va::Handlers::NestedField.new(condition, rule_hash) }

      before do
        allow(test_instance).to receive(:rule_hash).and_return(rule_hash)
        allow(test_instance).to receive(:get_value_from_reader_data).and_return('reader_value')
      end

      it 'covers get_value with reader parent_type and enhanced reader field' do
        result = test_instance.send(:get_value, obj, 'test_key')
        expect(test_instance).to have_received(:get_value_from_reader_data).with(obj, 'test_key')
        expect(result).to eq('reader_value')
      end
    end

    context 'with hash-based evaluation' do
      let(:rule_hash) { {} }
      let(:test_instance) { Va::Handlers::NestedField.new(condition, rule_hash) }

      before do
        allow(test_instance).to receive(:rule_hash).and_return(rule_hash)
      end

      it 'returns obj[key] when perform_hash_based_evaluation? is true, obj is a Hash, and key exists' do
        hash_obj = { 'status' => 'open', 'priority' => 'high' }
        allow(test_instance).to receive(:perform_hash_based_evaluation?).with(hash_obj).and_return(true)

        result = test_instance.send(:get_value, hash_obj, 'status')
        expect(result).to eq('open')
      end
    end

    context 'with getter method' do
      let(:rule_hash) { { getter: 'custom_getter' } }
      let(:test_instance) { Va::Handlers::NestedField.new(condition, rule_hash) }

      before do
        allow(test_instance).to receive(:rule_hash).and_return(rule_hash)
        allow(obj).to receive(:safe_send).with('custom_getter', { name: 'test_key' }).and_return('getter_value')
      end

      it 'covers get_value with getter method' do
        result = test_instance.send(:get_value, obj, 'test_key')
        expect(obj).to have_received(:safe_send).with('custom_getter', { name: 'test_key' })
        expect(result).to eq('getter_value')
      end
    end

    context 'without getter method' do
      let(:rule_hash) { {} }
      let(:test_instance) { Va::Handlers::NestedField.new(condition, rule_hash) }

      before do
        allow(test_instance).to receive(:rule_hash).and_return(rule_hash)
        allow(obj).to receive(:safe_send).with('test_key').and_return('direct_value')
      end

      it 'covers get_value without getter method' do
        result = test_instance.send(:get_value, obj, 'test_key')
        expect(obj).to have_received(:safe_send).with('test_key')
        expect(result).to eq('direct_value')
      end
    end
  end

  context 'get_value_from_subflow_data method coverage' do
    let(:condition) { RuleEngine::Condition.new({ name: 'condition', operator: 'eq' }) }
    let(:rule_hash) { { evaluate_on: 'test_key' } }
    let(:test_instance) { Va::Handlers::NestedField.new(condition, rule_hash) }
    let(:obj) { { 'test_key' => { 'nested_key' => 'nested_value' } } }

    before do
      allow(test_instance).to receive(:rule_hash).and_return(rule_hash)
    end

    it 'covers get_value_from_subflow_data with nested key' do
      result = test_instance.send(:get_value_from_subflow_data, obj, 'nested_key')
      expect(result).to eq('nested_value')
    end

    it 'covers get_value_from_subflow_data with missing key' do
      result = test_instance.send(:get_value_from_subflow_data, obj, 'missing_key')
      expect(result).to be_nil
    end

    it 'covers get_value_from_subflow_data with blank subflow_data' do
      obj['test_key'] = nil
      result = test_instance.send(:get_value_from_subflow_data, obj, 'nested_key')
      expect(result).to be_nil
    end

    it 'covers line 142 - get_value_from_subflow_data with symbol key access' do
      obj['test_key'] = { nested_key: 'symbol_value' }
      result = test_instance.send(:get_value_from_subflow_data, obj, 'nested_key')
      expect(result).to eq('symbol_value')
    end

    it 'covers line 142 - get_value_from_subflow_data with string key access when symbol key fails' do
      obj['test_key'] = { 'nested_key' => 'string_value' }
      result = test_instance.send(:get_value_from_subflow_data, obj, 'nested_key')
      expect(result).to eq('string_value')
    end

    it 'covers line 142 - get_value_from_subflow_data with non-Hash accumulator' do
      obj['test_key'] = 'not_a_hash'
      result = test_instance.send(:get_value_from_subflow_data, obj, 'nested_key')
      expect(result).to be_nil
    end
  end
end
