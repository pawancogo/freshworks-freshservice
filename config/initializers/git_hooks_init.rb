if Rails.env.development?

	module GitHooksIntegration

		def self.init
			# Move files to .git/hooks folder
			which_ruby = %x(which ruby).chomp("\n")
			%x(echo "#!#{which_ruby}\n$(cat #{Rails.root}/.github/commit-msg)" > #{Rails.root}/.git/hooks/commit-msg)
			%x(echo "$(cat #{Rails.root}/.github/pre-commit)" > #{Rails.root}/.git/hooks/pre-commit)

			# make the files executable
			%x(chmod +x .git/hooks/commit-msg)
			%x(chmod +x .git/hooks/pre-commit)
		end
	end

	GitHooksIntegration.init

end
