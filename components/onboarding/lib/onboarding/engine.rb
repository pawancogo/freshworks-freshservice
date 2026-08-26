# frozen_string_literal: true

module Onboarding
	class Engine < ::Rails::Engine
		isolate_namespace Onboarding
		# I18n.load_path += Dir[config.root.join('config', 'locales', '*.yml')]

		# need to set load paths in advance
		initializer 'Onboarding Engine', before: :set_load_path do
			require "#{Onboarding::Engine.root}/config/privileges.rb"
			Rails.application.attach_(self)
		end
	end
end
