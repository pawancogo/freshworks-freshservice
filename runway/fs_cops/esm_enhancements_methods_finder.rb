# frozen_string_literal: true

module RuboCop
  module Cop
    class EsmEnhancementsMethodsFinder < RuboCop::Cop::Base
      MSG = 'Do not call the method : `%{name}` , by default all the accounts will be ESM'

      def on_send(node)
        [:enable_esm_enhancements, :disable_esm_enhancements, :create_base_workspaces, :create_base_workspaces_util, :spec_setup_esm, :spec_clear_esm, :esm_enhancements_enabled].each do |method_name|
          add_offense(node, message: MSG % {name: method_name}) if node.method?(method_name)
        end
      end
    end
  end
end
