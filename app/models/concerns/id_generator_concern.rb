# frozen_string_literal: true

# Assigns id (and optionally a display-id column in choice mode) from id generator
# tables before saving, so the same id can be used in DB and formserv.
#
# Configuration (class-level): single class method with all options.
#   id_generator_options(
#     table: 'formserv_field_id_generator',       # required
#     mode: :field,                                # :field (default) or :choice
#     redis_key_proc: -> { ... },                  # required for :choice mode
#     enabled: -> { ... },                         # optional; when false, id is not pre-allocated
#     display_id_column: :display_id              # optional; column for choice display id (default :display_id)
#   )
#
# Field mode: INSERT into table, use returned id as self.id.
# Choice mode: Generate display_id via RedisDisplayId.increment(redis_key), INSERT (display_id, timestamps),
# set self.id and self.send(display_id_column)= result[:display_id].
#
# Example (field):
#   id_generator_options(
#     table: 'formserv_field_id_generator',
#     enabled: -> { Account.current.formserv_module_configuration_from_cache('Itil::ProblemField')&.write_mode_formserv? }
#   )
#
# Example (choice, custom display_id column):
#   id_generator_options(
#     table: 'formserv_field_choice_id_generator',
#     mode: :choice,
#     redis_key_proc: -> { "#{$redis_namespace}:#{Redis::RedisKeys.key(:itil_picklist_value_display_id, Account.current.id)}" },
#     display_id_column: :status_id,
#     enabled: -> { ... }
#   )
#
module IdGeneratorConcern
  extend ActiveSupport::Concern

  included do
    before_validation :assign_id_from_generator, on: :create
    # rubocop:disable Cop/CopDisableFinder, ThreadSafety/ClassAndModuleAttributes
    cattr_accessor :id_generator_table,
                   :id_generator_mode,
                   :id_generator_redis_key_proc,
                   :id_generator_enabled,
                   :id_generator_display_id_column,
                   instance_accessor: false
    # rubocop:enable Cop/CopDisableFinder, ThreadSafety/ClassAndModuleAttributes

    attr_accessor :virtual_id
  end

  class_methods do
    def id_generator_options(options = {})
      return if options.blank?

      self.id_generator_table = options.fetch(:table)
      self.id_generator_mode = options.fetch(:mode, :field)
      self.id_generator_redis_key_proc = options[:redis_key_proc]
      self.id_generator_enabled = options[:enabled]
      self.id_generator_display_id_column = options.fetch(:display_id_column, :display_id)
    end
  end

  private

  def assign_id_from_generator
    return if id.present? && (choice_mode? ? attribute_present?(id_generator_display_id_column) : true)
    return unless id_generator_enabled?

    table = self.class.id_generator_table
    raise "IdGenerator: table not set for #{self.class.name}" if table.blank?

    if virtual_id.present?
      self.id = virtual_id
      return
    end

    if choice_mode?
      assign_choice_id(table)
    else
      assign_field_id(table)
    end
  end

  def id_generator_enabled?
    proc = self.class.id_generator_enabled
    return true if proc.nil?
    return proc unless proc.respond_to?(:call)

    # Pass the record so the proc can use instance methods when needed (e.g. record.problem_choice?)
    proc.arity.zero? ? proc.call : proc.call(self)
  end

  def choice_mode?
    self.class.id_generator_mode == :choice
  end

  def id_generator_display_id_column
    self.class.id_generator_display_id_column || :display_id
  end

  def assign_field_id(table)
    return if id.present?

    self.id = Field::IdGenerator.next_field_id(table)
  end

  def assign_choice_id(table)
    key_proc = self.class.id_generator_redis_key_proc
    raise 'IdGenerator: redis_key_proc required for choice mode' if key_proc.blank?

    # redis_key = key_proc.respond_to?(:call) ? key_proc.call : key_proc
    redis_key = key_proc.arity.zero? ? key_proc.call : key_proc.call(self)

    result = Field::IdGenerator.next_choice_id(table, redis_key)
    self.id = result[:id]
    public_send("#{id_generator_display_id_column}=", result[:display_id])
  end
end
