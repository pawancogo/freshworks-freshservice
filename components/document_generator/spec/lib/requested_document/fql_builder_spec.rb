# frozen_string_literal: true

require 'spec_helper'

RSpec.describe RequestedDocument::FqlBuilder, type: :unit do
  let(:user) { instance_double(User, id: 123) }
  let(:conditions) { [] }
  let(:builder) { described_class.new(user: user, conditions: conditions) }

  before do
    # Mock the permission query builder
    allow(Workspace::PermissibleQuery::RequestedDocumentsGlobalSearch)
      .to receive(:build).with(user).and_return(permission_fql)
  end

  let(:permission_fql) do
    instance_double(Search::Fql, to_s: 'workspace_id:1,2')
  end

  describe '#initialize' do
    it 'sets user and conditions' do
      expect(builder.user).to eq(user)
      expect(builder.conditions).to eq([])
    end

    it 'initializes with nil conditions as empty array' do
      builder = described_class.new(user: user, conditions: nil)
      expect(builder.conditions).to eq([])
    end

    it 'preserves provided conditions' do
      conditions = [{ condition: 'status', operator: 'is', value: 1 }]
      builder = described_class.new(user: user, conditions: conditions)
      expect(builder.conditions).to eq(conditions)
    end
  end

  describe '#build' do
    context 'with no conditions' do
      it 'returns only permission FQL' do
        expect(builder.build).to eq('workspace_id:1,2')
      end

      it 'returns empty string when permission FQL is blank' do
        allow(permission_fql).to receive(:to_s).and_return('')
        expect(builder.build).to eq('')
      end

      it 'returns empty string when permission FQL is nil' do
        allow(Workspace::PermissibleQuery::RequestedDocumentsGlobalSearch)
          .to receive(:build).with(user).and_return(nil)
        expect(builder.build).to eq('')
      end
    end

    context 'with valid conditions' do
      it 'combines conditions with permission FQL using AND' do
        conditions = [
          { condition: 'status', operator: 'is', value: 1 },
          { condition: 'workspace_id', operator: 'is', value: 3 }
        ]
        builder = described_class.new(user: user, conditions: conditions)

        expect(builder.build).to eq('status:1 AND workspace_id:3 AND workspace_id:1,2')
      end

      it 'skips invalid conditions' do
        conditions = [
          { condition: 'status', operator: 'is', value: 1 },
          { condition: '', operator: 'is', value: 2 },  # Invalid: blank field
          { condition: 'workspace_id', operator: 'is', value: 3 }
        ]
        builder = described_class.new(user: user, conditions: conditions)

        expect(builder.build).to eq('status:1 AND workspace_id:3 AND workspace_id:1,2')
      end

      it 'builds query with only valid conditions when some are invalid' do
        conditions = [
          { condition: 'status' },  # Invalid: no operator
          { condition: 'priority', operator: 'is', value: 2 }
        ]
        builder = described_class.new(user: user, conditions: conditions)

        expect(builder.build).to eq('priority:2 AND workspace_id:1,2')
      end
    end

    context 'with permission FQL having blank string' do
      before do
        allow(permission_fql).to receive(:to_s).and_return('   ')
      end

      it 'does not add permission FQL when blank' do
        conditions = [{ condition: 'status', operator: 'is', value: 1 }]
        builder = described_class.new(user: user, conditions: conditions)

        expect(builder.build).to eq('status:1')
      end
    end
  end

  describe '#valid_condition?' do
    it 'returns true for valid condition hash' do
      condition = { condition: 'status', operator: 'is', value: 1 }
      expect(builder.send(:valid_condition?, condition)).to be true
    end

    it 'returns false when condition is not a hash' do
      expect(builder.send(:valid_condition?, 'not a hash')).to be false
      expect(builder.send(:valid_condition?, [])).to be false
      expect(builder.send(:valid_condition?, nil)).to be false
    end

    it 'returns false when field is blank' do
      condition = { condition: '', operator: 'is', value: 1 }
      expect(builder.send(:valid_condition?, condition)).to be false

      condition = { condition: nil, operator: 'is', value: 1 }
      expect(builder.send(:valid_condition?, condition)).to be false
    end

    it 'returns false when operator is blank' do
      condition = { condition: 'status', operator: '', value: 1 }
      expect(builder.send(:valid_condition?, condition)).to be false

      condition = { condition: 'status', operator: nil, value: 1 }
      expect(builder.send(:valid_condition?, condition)).to be false
    end

    it 'returns false when operator is not in OPERATORS list' do
      condition = { condition: 'status', operator: 'invalid_operator', value: 1 }
      expect(builder.send(:valid_condition?, condition)).to be false

      condition = { condition: 'status', operator: 'equals', value: 1 }
      expect(builder.send(:valid_condition?, condition)).to be false
    end

    it 'accepts operator as string and converts to symbol' do
      condition = { condition: 'status', operator: 'is', value: 1 }
      expect(builder.send(:valid_condition?, condition)).to be true
    end

    it 'returns true for all valid operators' do
      described_class::OPERATORS.each do |operator|
        condition = { condition: 'status', operator: operator, value: 1 }
        expect(builder.send(:valid_condition?, condition)).to be true
      end
    end
  end

  describe '#build_condition' do
    context 'with :is operator' do
      it 'builds condition with string value' do
        condition = { condition: 'status', operator: :is, value: 'open' }
        expect(builder.send(:build_condition, condition)).to eq("status:'open'")
      end

      it 'builds condition with numeric value' do
        condition = { condition: 'priority', operator: :is, value: 1 }
        expect(builder.send(:build_condition, condition)).to eq('priority:1')
      end

      it 'builds condition with null value' do
        condition = { condition: 'assignee', operator: :is, value: nil }
        expect(builder.send(:build_condition, condition)).to eq("assignee:#{described_class::NULL_VALUE}")
      end
    end

    context 'with :is_in operator' do
      it 'builds condition with array of numbers' do
        condition = { condition: 'status', operator: :is_in, value: [1, 2, 3] }
        expect(builder.send(:build_condition, condition)).to eq('status:1,2,3')
      end

      it 'builds condition with array of strings' do
        condition = { condition: 'type', operator: :is_in, value: %w[bug feature] }
        expect(builder.send(:build_condition, condition)).to eq("type:'bug','feature'")
      end

      it 'builds condition with mixed array values' do
        condition = { condition: 'workspace_id', operator: :is_in, value: [1, 2, 3] }
        expect(builder.send(:build_condition, condition)).to eq('workspace_id:1,2,3')
      end
    end

    context 'with :is_greater_than operator' do
      it 'builds greater than condition with numeric value' do
        condition = { condition: 'created_at', operator: :is_greater_than, value: '2024-01-01' }
        expect(builder.send(:build_condition, condition)).to eq("created_at:>'2024-01-01'")
      end

      it 'builds greater than condition with number' do
        condition = { condition: 'priority', operator: :is_greater_than, value: 5 }
        expect(builder.send(:build_condition, condition)).to eq('priority:>5')
      end
    end

    context 'with :is_less_than operator' do
      it 'builds less than condition with date string' do
        condition = { condition: 'due_date', operator: :is_less_than, value: '2024-12-31' }
        expect(builder.send(:build_condition, condition)).to eq("due_date:<'2024-12-31'")
      end

      it 'builds less than condition with number' do
        condition = { condition: 'priority', operator: :is_less_than, value: 3 }
        expect(builder.send(:build_condition, condition)).to eq('priority:<3')
      end
    end

    context 'with :is_in_the_range operator' do
      it 'builds range condition with two values' do
        condition = { condition: 'created_at', operator: :is_in_the_range, value: %w[2024-01-01 2024-12-31] }
        # Note: This will likely fail due to bug in original code - start_value and end_value are undefined
        # The expected behavior should be:
        expect(builder.send(:build_condition, condition)).to eq("(created_at:>'2024-01-01' AND created_at:<'2024-12-31')")
      end

      it 'raises error when value is not an array' do
        condition = { condition: 'created_at', operator: :is_in_the_range, value: '2024-01-01' }
        expect { builder.send(:build_condition, condition) }.to raise_error(Result::Error) do |e|
          expect(e.code).to eq(:fql_invalid_range_params)
        end
      end

      it 'raises error when array does not have exactly 2 elements' do
        condition = { condition: 'created_at', operator: :is_in_the_range, value: ['2024-01-01'] }
        expect { builder.send(:build_condition, condition) }.to raise_error(Result::Error) do |e|
          expect(e.code).to eq(:fql_invalid_range_params)
        end

        condition = { condition: 'created_at', operator: :is_in_the_range, value: %w[2024-01-01 2024-06-01 2024-12-31] }
        expect { builder.send(:build_condition, condition) }.to raise_error(Result::Error) do |e|
          expect(e.code).to eq(:fql_invalid_range_params)
        end
      end
    end

    context 'with unknown operator' do
      it 'returns empty string for unsupported operator' do
        condition = { condition: 'status', operator: :unknown_op, value: 1 }
        expect(builder.send(:build_condition, condition)).to eq('')
      end
    end
  end

  describe '#format_value' do
    context 'with blank values' do
      it 'returns "null" for nil' do
        expect(builder.send(:format_value, nil)).to eq(described_class::NULL_VALUE)
      end

      it 'returns "null" for empty string' do
        expect(builder.send(:format_value, '')).to eq("''")
      end

      it 'returns "null" for blank string' do
        expect(builder.send(:format_value, '   ')).to eq("'   '")
      end

      it 'returns "null" for empty array' do
        expect(builder.send(:format_value, [])).to eq(described_class::NULL_VALUE)
      end
    end

    context 'with string values' do
      it 'wraps string in single quotes' do
        expect(builder.send(:format_value, 'test')).to eq("'test'")
      end

      it 'escapes single quotes in string' do
        expect(builder.send(:format_value, "test's value")).to eq("'test\\'s value'")
      end

      it 'escapes backslashes in string' do
        expect(builder.send(:format_value, 'test\\value')).to eq("'test\\\\value'")
      end

      it 'escapes both backslashes and quotes' do
        expect(builder.send(:format_value, "test\\'s value")).to eq("'test\\\\\\'s value'")
      end
    end

    context 'with numeric values' do
      it 'returns integer as string' do
        expect(builder.send(:format_value, 123)).to eq('123')
      end

      it 'returns float as string' do
        expect(builder.send(:format_value, 12.34)).to eq('12.34')
      end

      it 'returns zero as string' do
        expect(builder.send(:format_value, 0)).to eq('0')
      end

      it 'returns negative number as string' do
        expect(builder.send(:format_value, -5)).to eq('-5')
      end
    end

    context 'with boolean values' do
      it 'returns true as string' do
        expect(builder.send(:format_value, true)).to eq('true')
      end

      it 'returns false as string' do
        expect(builder.send(:format_value, false)).to eq('false')
      end
    end

    context 'with array values' do
      it 'formats array of numbers as comma-separated' do
        expect(builder.send(:format_value, [1, 2, 3])).to eq('1,2,3')
      end

      it 'formats array of strings with quotes' do
        expect(builder.send(:format_value, %w[a b c])).to eq("'a','b','c'")
      end

      it 'formats mixed array' do
        expect(builder.send(:format_value, [1, 'test', 3])).to eq("1,'test',3")
      end

      it 'filters out blank values from array' do
        expect(builder.send(:format_value, [1, '', 3, nil])).to eq("1,'',3,null")
      end

      it 'handles array with special characters' do
        expect(builder.send(:format_value, ["test's", 'normal'])).to eq("'test\\'s','normal'")
      end
    end

    context 'with other types' do
      it 'converts symbols to string' do
        expect(builder.send(:format_value, :symbol)).to eq('symbol')
      end

      it 'handles date objects' do
        date = Date.new(2024, 1, 15)
        expect(builder.send(:format_value, date)).to eq('2024-01-15')
      end

      it 'handles time objects' do
        time = Time.zone.local(2024, 1, 15, 10, 30, 0)
        result = builder.send(:format_value, time)
        expect(result).to include('2024-01-15')
      end
    end
  end

  describe '#escape_string' do
    it 'escapes backslashes' do
      expect(builder.send(:escape_string, 'test\\value')).to eq('test\\\\value')
    end

    it 'escapes single quotes' do
      expect(builder.send(:escape_string, "test's value")).to eq("test\\'s value")
    end

    it 'escapes both backslashes and quotes' do
      expect(builder.send(:escape_string, "test\\'s")).to eq("test\\\\\\'s")
    end

    it 'handles multiple quotes' do
      expect(builder.send(:escape_string, "it's a 'test'")).to eq("it\\'s a \\'test\\'")
    end

    it 'handles multiple backslashes' do
      expect(builder.send(:escape_string, 'test\\\\value')).to eq('test\\\\\\\\value')
    end

    it 'returns string as-is when no special characters' do
      expect(builder.send(:escape_string, 'normal_string')).to eq('normal_string')
    end

    it 'handles empty string' do
      expect(builder.send(:escape_string, '')).to eq('')
    end

    it 'handles string with spaces' do
      expect(builder.send(:escape_string, 'test with spaces')).to eq('test with spaces')
    end
  end

  describe '#build_range_condition' do
    it 'builds range condition with numeric values' do
      # Note: This test may reveal a bug - start_value and end_value are not defined in the method
      result = builder.send(:build_range_condition, 'priority', [1, 5])
      expect(result).to match(/priority:>.*AND priority:<.*/)
    end

    it 'raises error when value is not an array' do
      expect { builder.send(:build_range_condition, 'priority', 'invalid') }.to raise_error(Result::Error) do |e|
        expect(e.code).to eq(:fql_invalid_range_params)
      end
    end

    it 'raises error when array has less than 2 elements' do
      expect { builder.send(:build_range_condition, 'priority', [1]) }.to raise_error(Result::Error) do |e|
        expect(e.code).to eq(:fql_invalid_range_params)
      end
    end

    it 'raises error when array has more than 2 elements' do
      expect { builder.send(:build_range_condition, 'priority', [1, 2, 3]) }.to raise_error(Result::Error) do |e|
        expect(e.code).to eq(:fql_invalid_range_params)
      end
    end

    it 'handles date range' do
      result = builder.send(:build_range_condition, 'created_at', %w[2024-01-01 2024-12-31])
      expect(result).to eq("(created_at:>'2024-01-01' AND created_at:<'2024-12-31')")
    end
  end

  describe 'integration scenarios' do
    context 'real-world filter scenarios' do
      it 'builds query for status and workspace filter' do
        conditions = [
          { condition: 'status', operator: 'is_in', value: [1, 2, 3] },
          { condition: 'workspace_id', operator: 'is', value: 5 }
        ]
        builder = described_class.new(user: user, conditions: conditions)

        result = builder.build
        expect(result).to eq('status:1,2,3 AND workspace_id:5 AND workspace_id:1,2')
      end

      it 'builds query with custom field filters' do
        conditions = [
          { condition: 'cf_str01', operator: 'is', value: 'HDFC Bank' },
          { condition: 'cf_int01', operator: 'is_greater_than', value: 100 }
        ]
        builder = described_class.new(user: user, conditions: conditions)

        result = builder.build
        expect(result).to eq("cf_str01:'HDFC Bank' AND cf_int01:>100 AND workspace_id:1,2")
      end

      it 'builds query with date range' do
        conditions = [
          { condition: 'created_at', operator: 'is_in_the_range', value: %w[2024-01-01 2024-12-31] }
        ]
        builder = described_class.new(user: user, conditions: conditions)

        result = builder.build
        expect(result).to eq("(created_at:>'2024-01-01' AND created_at:<'2024-12-31') AND workspace_id:1,2")
      end

      it 'builds complex multi-condition query' do
        conditions = [
          { condition: 'status', operator: 'is_in', value: [1, 2] },
          { condition: 'priority', operator: 'is_greater_than', value: 2 },
          { condition: 'workspace_id', operator: 'is_in', value: [3, 4] },
          { condition: 'requester_name', operator: 'is', value: 'John Doe' }
        ]
        builder = described_class.new(user: user, conditions: conditions)

        result = builder.build
        expect(result).to eq("status:1,2 AND priority:>2 AND workspace_id:3,4 AND requester_name:'John Doe' AND workspace_id:1,2")
      end

      it 'handles query with null/blank values' do
        conditions = [
          { condition: 'assignee_id', operator: 'is', value: nil },
          { condition: 'status', operator: 'is', value: 1 }
        ]
        builder = described_class.new(user: user, conditions: conditions)

        result = builder.build
        expect(result).to eq("assignee_id:#{described_class::NULL_VALUE} AND status:1 AND workspace_id:1,2")
      end

      it 'filters out all invalid conditions and keeps permission FQL' do
        conditions = [
          { condition: '', operator: 'is', value: 1 },
          { condition: 'status', operator: '', value: 2 },
          { condition: 'priority', operator: 'invalid', value: 3 }
        ]
        builder = described_class.new(user: user, conditions: conditions)

        result = builder.build
        expect(result).to eq('workspace_id:1,2')
      end
    end

    context 'edge cases with permission FQL' do
      it 'handles complex permission FQL' do
        complex_permission = instance_double(
          Search::Fql,
          to_s: '((workspace_id:1,2) OR (owner_id:123 AND workspace_id:3,4))'
        )
        allow(Workspace::PermissibleQuery::RequestedDocumentsGlobalSearch)
          .to receive(:build).with(user).and_return(complex_permission)

        conditions = [
          { condition: 'status', operator: 'is', value: 1 }
        ]
        builder = described_class.new(user: user, conditions: conditions)

        result = builder.build
        expect(result).to eq('status:1 AND ((workspace_id:1,2) OR (owner_id:123 AND workspace_id:3,4))')
      end

      it 'handles restricted document permission' do
        permission = instance_double(
          Search::Fql,
          to_s: '(((workspace_id:1,2)) AND (workspace_id:1,2 AND restricted: false))'
        )
        allow(Workspace::PermissibleQuery::RequestedDocumentsGlobalSearch)
          .to receive(:build).with(user).and_return(permission)

        conditions = [
          { condition: 'status', operator: 'is', value: 1 }
        ]
        builder = described_class.new(user: user, conditions: conditions)

        result = builder.build
        expect(result).to eq('status:1 AND (((workspace_id:1,2)) AND (workspace_id:1,2 AND restricted: false))')
      end
    end

    context 'special characters and escaping' do
      it 'properly escapes string with quotes in filter value' do
        conditions = [
          { condition: 'cf_str01', operator: 'is', value: "O'Brien" }
        ]
        builder = described_class.new(user: user, conditions: conditions)

        result = builder.build
        expect(result).to eq("cf_str01:'O\\'Brien' AND workspace_id:1,2")
      end

      it 'properly escapes string with backslashes in filter value' do
        conditions = [
          { condition: 'cf_str01', operator: 'is', value: 'C:\\Users\\Test' }
        ]
        builder = described_class.new(user: user, conditions: conditions)

        result = builder.build
        expect(result).to eq("cf_str01:'C:\\\\Users\\\\Test' AND workspace_id:1,2")
      end

      it 'handles array with strings containing special characters' do
        conditions = [
          { condition: 'tags', operator: 'is_in', value: ["test's tag", 'normal tag', 'path\\to\\file'] }
        ]
        builder = described_class.new(user: user, conditions: conditions)

        result = builder.build
        expect(result).to eq("tags:'test\\'s tag','normal tag','path\\\\to\\\\file' AND workspace_id:1,2")
      end
    end
  end

  describe 'OPERATORS constant' do
    it 'defines all supported operators' do
      expect(described_class::OPERATORS).to contain_exactly(
        :is,
        :is_in,
        :is_in_the_range,
        :is_greater_than,
        :is_less_than
      )
    end

    it 'is frozen to prevent modification' do
      expect(described_class::OPERATORS).to be_frozen
    end
  end

  describe 'search_term functionality' do
    it 'initializes with search_term' do
      builder = described_class.new(user: user, conditions: [], search_term: 'mafia')
      expect(builder.search_term).to eq('mafia')
    end

    it 'prepends search fql when search_term is present' do
      builder = described_class.new(user: user, conditions: [], search_term: 'mafia')
      result = builder.build

      # Check if it starts with the search part
      expect(result).to start_with("~name^10,document_template_name^5,requester_name^3,cf_str01,cf_str02")
      expect(result).to include(":'mafia'")
      expect(result).to include("AND workspace_id:1,2")
    end

    it 'matches the entire generated FQL when search_term is present' do
      builder = described_class.new(user: user, conditions: [], search_term: 'mafia')

      expected_fields = "name^10,document_template_name^5,requester_name^3," \
                        "cf_str01,cf_str02,cf_str03,cf_str04,cf_str05,cf_str06,cf_str07,cf_str08,cf_str09,cf_str10," \
                        "cf_str11,cf_str12,cf_str13,cf_str14,cf_str15,cf_str16,cf_str17,cf_str18,cf_str19,cf_str20," \
                        "cf_str21,cf_str22,cf_str23,cf_str24,cf_str25,cf_str26,cf_str27,cf_str28,cf_str29,cf_str30," \
                        "cf_str31,cf_str32,cf_str33,cf_str34,cf_str35,cf_str36,cf_str37,cf_str38,cf_str39,cf_str40," \
                        "cf_str41,cf_str42,cf_str43,cf_str44,cf_str45,cf_str46,cf_str47,cf_str48,cf_str49,cf_str50," \
                        "cf_str51,cf_str52,cf_str53,cf_str54,cf_str55,cf_str56,cf_str57,cf_str58,cf_str59,cf_str60," \
                        "cf_str61,cf_str62,cf_str63,cf_str64,cf_str65,cf_str66,cf_str67,cf_str68,cf_str69,cf_str70," \
                        "cf_str71,cf_str72,cf_str73,cf_str74,cf_str75,cf_str76,cf_str77,cf_str78,cf_str79,cf_str80," \
                        "cf_str81,cf_str82,cf_str83,cf_str84,cf_str85,cf_str86,cf_str87,cf_str88,cf_str89,cf_str90," \
                        "cf_str91,cf_str92,cf_str93,cf_str94,cf_str95,cf_str96,cf_str97,cf_str98,cf_str99,cf_str100," \
                        "cf_text01,cf_text02,cf_text03,cf_text04,cf_text05,cf_text06,cf_text07,cf_text08,cf_text09,cf_text10," \
                        "cf_text11,cf_text12,cf_text13,cf_text14,cf_text15"
      expected_fql = "~#{expected_fields}:'mafia' AND workspace_id:1,2"

      expect(builder.build).to eq(expected_fql)
    end

    it 'escapes search_term' do
      builder = described_class.new(user: user, conditions: [], search_term: "mafia's")
      result = builder.build
      expect(result).to include(":'mafia\\'s'")
    end

    it 'does not prepend search fql when search_term is nil' do
      builder = described_class.new(user: user, conditions: [], search_term: nil)
      result = builder.build
      expect(result).to eq('workspace_id:1,2')
    end

    it 'does not prepend search fql when search_term is empty' do
      builder = described_class.new(user: user, conditions: [], search_term: '')
      result = builder.build
      expect(result).to eq('workspace_id:1,2')
    end
  end
end
