# frozen_string_literal: true

require 'spec_helper'

# Rails 7+ rejects `.new` on abstract AR models. Anonymous spec models use this
# existing table so they can be instantiated; nothing is persisted.
SPEC_INSTANTIATION_TABLE = 'accounts'

RSpec.describe IdGeneratorConcern, type: :model do

  def field_model_class(table: 'formserv_field_id_generator', **options)
    defaults = { table: table, enabled: -> { true } }
    Class.new(ApplicationRecord) do
      self.table_name = SPEC_INSTANTIATION_TABLE
      include IdGeneratorConcern
      id_generator_options(defaults.merge(options))
    end
  end

  def choice_model_class(table: 'formserv_choice_id_generator', redis_key_proc:, **options)
    defaults = {
      table: table,
      mode: :choice,
      redis_key_proc: redis_key_proc,
      enabled: -> { true }
    }
    Class.new(ApplicationRecord) do
      self.table_name = SPEC_INSTANTIATION_TABLE
      attribute :display_id, :integer
      attribute :status_id, :integer
      include IdGeneratorConcern
      id_generator_options(defaults.merge(options))
    end
  end

  describe '.id_generator_options' do
    it 'returns without configuring when options are blank' do
      klass = Class.new(ApplicationRecord) do
        self.abstract_class = true
        include IdGeneratorConcern
        id_generator_options({})
      end
      expect(klass.id_generator_table).to be_nil
    end

    it 'returns without configuring when options are nil' do
      klass = Class.new(ApplicationRecord) do
        self.abstract_class = true
        include IdGeneratorConcern
        id_generator_options(nil)
      end
      expect(klass.id_generator_table).to be_nil
    end

    it 'sets table, default mode :field, default display_id_column :display_id, and optional procs' do
      enabled_proc = -> { true }
      redis_proc = -> { 'redis-key' }
      klass = Class.new(ApplicationRecord) do
        self.abstract_class = true
        include IdGeneratorConcern
        id_generator_options(
          table: 'my_table',
          redis_key_proc: redis_proc,
          enabled: enabled_proc
        )
      end
      expect(klass.id_generator_table).to eq('my_table')
      expect(klass.id_generator_mode).to eq(:field)
      expect(klass.id_generator_redis_key_proc).to be(redis_proc)
      expect(klass.id_generator_enabled).to be(enabled_proc)
      expect(klass.id_generator_display_id_column).to eq(:display_id)
    end

    it 'accepts mode :choice and custom display_id_column' do
      klass = Class.new(ApplicationRecord) do
        self.abstract_class = true
        include IdGeneratorConcern
        id_generator_options(
          table: 'choice_table',
          mode: :choice,
          redis_key_proc: -> { 'k' },
          display_id_column: :status_id
        )
      end
      expect(klass.id_generator_mode).to eq(:choice)
      expect(klass.id_generator_display_id_column).to eq(:status_id)
    end
  end

  describe '#assign_id_from_generator (via before_validation on :create)' do
    context 'field mode' do
      it 'returns early when id is already present' do
        klass = field_model_class
        allow(Field::IdGenerator).to receive(:next_field_id)
        record = klass.new
        record.id = 99
        record.valid?
        expect(Field::IdGenerator).not_to have_received(:next_field_id)
        expect(record.id).to eq(99)
      end

      it 'does nothing when id_generator_enabled? is false via non-callable' do
        klass = field_model_class(enabled: false)
        allow(Field::IdGenerator).to receive(:next_field_id)
        record = klass.new
        record.valid?
        expect(Field::IdGenerator).not_to have_received(:next_field_id)
        expect(record.id).to be_nil
      end

      it 'does nothing when enabled proc returns false' do
        klass = field_model_class(enabled: -> { false })
        allow(Field::IdGenerator).to receive(:next_field_id)
        record = klass.new
        record.valid?
        expect(Field::IdGenerator).not_to have_received(:next_field_id)
      end

      it 'raises when table is not configured' do
        klass = Class.new(ApplicationRecord) do
          self.table_name = SPEC_INSTANTIATION_TABLE
          include IdGeneratorConcern
          id_generator_options(table: '', enabled: -> { true })
        end
        record = klass.new
        expect { record.valid? }.to raise_error(RuntimeError, /table not set/)
      end

      it 'assigns id from virtual_id and skips IdGenerator when virtual_id is present' do
        klass = field_model_class
        allow(Field::IdGenerator).to receive(:next_field_id)
        record = klass.new
        record.virtual_id = 42
        record.valid?
        expect(record.id).to eq(42)
        expect(Field::IdGenerator).not_to have_received(:next_field_id)
      end

      it 'calls Field::IdGenerator.next_field_id when id is blank' do
        klass = field_model_class(table: 'gen_table')
        allow(Field::IdGenerator).to receive(:next_field_id).with('gen_table').and_return(1001)
        record = klass.new
        record.valid?
        expect(record.id).to eq(1001)
      end
    end

    context 'choice mode' do
      it 'assigns id from virtual_id without calling next_choice_id' do
        klass = choice_model_class(redis_key_proc: -> { 'k' })
        allow(Field::IdGenerator).to receive(:next_choice_id)
        record = klass.new
        record.virtual_id = 77
        record.valid?
        expect(record.id).to eq(77)
        expect(Field::IdGenerator).not_to have_received(:next_choice_id)
      end

      it 'returns early when id and display_id column are both present' do
        klass = choice_model_class(redis_key_proc: -> { 'k' })
        allow(Field::IdGenerator).to receive(:next_choice_id)
        record = klass.new
        record.id = 1
        record.display_id = 2
        record.valid?
        expect(Field::IdGenerator).not_to have_received(:next_choice_id)
      end

      it 'continues when id is present but display_id column is blank' do
        klass = choice_model_class(redis_key_proc: -> { 'rk' })
        allow(Field::IdGenerator).to receive(:next_choice_id).and_return(id: 500, display_id: 600)
        record = klass.new
        record.id = 1
        record.display_id = nil
        record.valid?
        expect(Field::IdGenerator).to have_received(:next_choice_id).with('formserv_choice_id_generator', 'rk')
        expect(record.id).to eq(500)
        expect(record.display_id).to eq(600)
      end

      it 'raises when redis_key_proc is blank' do
        klass = Class.new(ApplicationRecord) do
          self.table_name = SPEC_INSTANTIATION_TABLE
          attribute :display_id, :integer
          include IdGeneratorConcern
          id_generator_options(
            table: 't',
            mode: :choice,
            redis_key_proc: nil,
            enabled: -> { true }
          )
        end
        record = klass.new
        expect { record.valid? }.to raise_error(RuntimeError, /redis_key_proc required/)
      end

      it 'uses redis_key_proc with arity zero without passing self' do
        klass = choice_model_class(redis_key_proc: -> { 'zero-arity-key' })
        allow(Field::IdGenerator).to receive(:next_choice_id).and_return(id: 7, display_id: 8)
        record = klass.new
        record.valid?
        expect(Field::IdGenerator).to have_received(:next_choice_id).with('formserv_choice_id_generator', 'zero-arity-key')
        expect(record.id).to eq(7)
        expect(record.display_id).to eq(8)
      end

      it 'passes self to redis_key_proc when arity is non-zero' do
        key_proc = proc do |rec|
          expect(rec).to be_a(ApplicationRecord)
          'arity-one-key'
        end
        klass = choice_model_class(redis_key_proc: key_proc)
        allow(Field::IdGenerator).to receive(:next_choice_id).and_return(id: 9, display_id: 10)
        record = klass.new
        record.valid?
        expect(Field::IdGenerator).to have_received(:next_choice_id).with('formserv_choice_id_generator', 'arity-one-key')
      end

      it 'writes to custom display_id_column' do
        klass = choice_model_class(
          redis_key_proc: -> { 'k' },
          display_id_column: :status_id
        )
        allow(Field::IdGenerator).to receive(:next_choice_id).and_return(id: 11, display_id: 12)
        record = klass.new
        record.valid?
        expect(record.id).to eq(11)
        expect(record.status_id).to eq(12)
      end
    end
  end

  describe '#id_generator_enabled? (via behavior)' do
    it 'treats nil enabled as true' do
      klass = Class.new(ApplicationRecord) do
        self.table_name = SPEC_INSTANTIATION_TABLE
        include IdGeneratorConcern
        id_generator_options(table: 't', enabled: nil)
      end
      allow(Field::IdGenerator).to receive(:next_field_id).and_return(1)
      record = klass.new
      record.valid?
      expect(Field::IdGenerator).to have_received(:next_field_id)
    end

    it 'uses zero-arity enabled proc with no arguments' do
      called_with = []
      klass = Class.new(ApplicationRecord) do
        self.table_name = SPEC_INSTANTIATION_TABLE
        include IdGeneratorConcern
        id_generator_options(
          table: 't',
          enabled: lambda {
            called_with << :called
            true
          }
        )
      end
      allow(Field::IdGenerator).to receive(:next_field_id).and_return(2)
      klass.new.valid?
      expect(called_with).to eq([:called])
    end

    it 'passes record to enabled proc when arity is non-zero' do
      enabled_arg = nil
      klass = Class.new(ApplicationRecord) do
        self.table_name = SPEC_INSTANTIATION_TABLE
        include IdGeneratorConcern
        id_generator_options(
          table: 't',
          enabled: ->(rec) { enabled_arg = rec; true }
        )
      end
      allow(Field::IdGenerator).to receive(:next_field_id).and_return(3)
      record = klass.new
      record.valid?
      expect(enabled_arg).to be(record)
      expect(enabled_arg).to be_a(ApplicationRecord)
    end
  end

  describe '#assign_field_id' do
    it 'does not overwrite id when already set (internal guard)' do
      klass = field_model_class
      allow(Field::IdGenerator).to receive(:next_field_id).and_return(999)
      # Force path: id blank at top of assign_id_from_generator but set inside assign_field_id
      # — normally unreachable from assign_id_from_generator; invoke directly to cover branch.
      record = klass.new
      record.id = 50
      record.send(:assign_field_id, klass.id_generator_table)
      expect(record.id).to eq(50)
      expect(Field::IdGenerator).not_to have_received(:next_field_id)
    end
  end

  describe '#id_generator_display_id_column' do
    it 'falls back to :display_id when class setting is nil' do
      klass = Class.new(ApplicationRecord) do
        self.table_name = SPEC_INSTANTIATION_TABLE
        include IdGeneratorConcern
        id_generator_options(table: 't', enabled: -> { true })
      end
      klass.id_generator_display_id_column = nil
      record = klass.new
      expect(record.send(:id_generator_display_id_column)).to eq(:display_id)
    end
  end
end
