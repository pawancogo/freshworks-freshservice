# frozen_string_literal: true

# This custom RuboCop cop checks for the usage of `msp?`, `itsm?`, or `mode` checks
# in conditional statements such as `if`, `elsif` and `unless`.
# It will register an offense if any of these checks are used in the conditions of these statements.

# MSP Design pattern guidelines: https://confluence.freshworks.com/pages/viewpage.action?pageId=531361170

# Cases that will trigger the cop:
# if object.msp?
# unless object.itsm?
# if any_condition || object.msp?
# if any_condition || (object.msp? && any_condition && (object.itsm? || any_condition)) || object.msp?
# unless any_condition && object.itsm?
# if object.mode == :itsm
# unless object.mode == :msp
# if object.mode == 'itsm'
# unless object.mode == 'msp'
# if object.mode.eql?(:itsm)
# unless object.mode.eql?(:msp)
# if object.mode.eql?('itsm')
# unless object.mode.eql?('msp')
# if object.mode != :itsm
# unless object.mode != :msp
# if object.mode != 'itsm'
# unless object.mode != 'msp'
# if object.mode.not_eql?(:itsm)
# unless object.mode.not_eql?(:msp)
# if object.mode.not_eql?('itsm')
# unless object.mode.not_eql?('msp')
# elsif object.mode == :itsm
# elsif object.mode == :msp
# elsif object.mode == 'itsm'
# elsif object.mode == 'msp'
# elsif object.mode.eql?(:itsm)
# elsif object.mode.eql?(:msp)
# elsif object.mode.eql?('itsm')
# elsif object.mode.eql?('msp')

# is_msp = Account.current.msp?

# Account.current.msp? ? do_something : do_nothing

# object.mode == :other_mode
# object.mode.eql?(:other_mode)
# object.mode != :other_mode
# object.mode.not_eql?(:other_mode)

# Cases that will not trigger the cop:
# object.mode = 'msp'
# object.mode = 'itsm'

module RuboCop
  module Cop
    module Msp
      class AccountModeCheck < RuboCop::Cop::Base
        MSG = 'Avoid using `msp?`, `itsm?`, or `mode` comparisons. Please follow the msp design pattern guidelines.'.freeze

        def_node_matcher :msp_itsm_check?, <<~PATTERN
          {
            (send (send _ _) {:msp? :itsm?})  # object.msp? or object.itsm?
            (send (send _ :mode) {:== :eql? :!= :not_eql?} {sym str})  # object.mode == :msp or object.mode == "itsm"
            (send (send (send _ _) :mode) {:== :eql? :!= :not_eql?} {sym str})  # object.method.mode == :msp (deeper chaining)
          }
        PATTERN

        def on_send(node)
          add_offense(node, message: MSG) if msp_itsm_check?(node)
        end
      end
    end
  end
end
