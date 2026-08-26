# frozen_string_literal: true
module InfraConcerns
  module AroundReplicaExtension
  extend ActiveSupport::Concern

  module ClassMethods
    # @actions - Array of action names
    # @options supports - if, unless
    # if: :method_name
    # unless: :method_name

    # usage: around_replica_for(actions: %i(index show), options: {if: :private_api?})
    # note:
    # 1. avoid using this in tandem with ReadsToSlave.
    # 2. cannot be used for global replica reads. Write your own logic there or just use
    #     `around_action :run_on_replica` after skipping `select_shard`.
    # 3. if a `select_shard` is overridden in the child controller,
    #    this will again be a no-op / may cause issues with nested connections
    def around_replica_for(actions: [], options: {})
      raise ArgumentError, 'invalid params `actions`, expected instance of array' if actions.empty? || !actions.is_a?(Array)

      # set class instance variable
      singleton_class.attr_reader :replica_actions

      local_actions = actions.each_with_object({}) do |action, hsh|
        key = action.to_sym
        hsh[key] ||= {}
        hsh[key][:if] = options[:if] if options[:if]
        hsh[key][:unless] = options[:unless] if options[:unless]
      end
      instance_variable_set(:@replica_actions, local_actions)
    end
  end

  private

  def select_shard(&block)
    klass = self.class
    return super(&block) unless klass.instance_variable_defined?(:@replica_actions)
    return super(&block) unless klass.replica_actions.key?(act = action_name.to_sym)

    evaluate = true
    if ifs = klass.replica_actions[act][:if]
      evaluate = safe_send(ifs)
    end
    if unlesses = klass.replica_actions[act][:unless]
      evaluate = evaluate && !safe_send(unlesses)
    end

    return super(&block) unless evaluate

    super { run_on_replica(&block) }
  end
  end
end
